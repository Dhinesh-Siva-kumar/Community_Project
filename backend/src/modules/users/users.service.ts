import { invalidateAccountState } from '../../middleware/authenticate';
import { disconnectUser } from '../../services/notifications.gateway';
import db from '../../config/db';
import { getOnlineUserIds, disconnectChatUser, isUserOnline } from '../chat/chat.gateway';
import { sendPushToUser } from '../../services/push.service';
import { disconnectCommunityUser } from '../posts/community.realtime';
import bcrypt from 'bcryptjs';
import { AppError } from '../../middleware/errorHandler';
import { isAdminRole } from '../../common/roles';
import { logAudit, listAuditLogs } from '../../services/audit.service';
import { HeardAbout, heardAboutLabel } from '../../common/dto/heard-about';
import { deleteUploadedFile } from '../../services/upload-storage.service';
import { storage, publicRefFromPath, ObjectRef } from '../../services/storage';
import { validateAddressHierarchy, getDivisionChain } from '../geography/geography.service';
import * as notificationsService from '../notifications/notifications.service';
import { calculateProfileCompletion, getProfileCompletionBreakdown } from './profile-completion';
import type {
  UpdateUserDtoType,
  AdminCreateUserDtoType,
  AdminResetPasswordDtoType,
  ChangeUserRoleDtoType,
  ChangePasswordDtoType,
  BroadcastNotificationDtoType,
} from './users.dto';
import { escapeLike } from '../../common/like';
import { whereUserName, whereEmail, getActorName } from '../../common/user-lookup';
import { toCsv } from '../../common/csv';
import { eventStartInstantSql } from '../events/event-time';
import { getUserCountry, applyNonAdminVisibilityRestriction } from '../../services/community-visibility.service';
import { assertOwnsUploads } from '../../services/upload-ownership.service';

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------
interface UserRow {
  id: string;
  email: string | null;
  user_name: string;
  display_name: string;
  phone_no: string | null;
  whatsapp_no: string | null;
  avatar: string | null;
  role: string;
  role_level: number;
  country_id: number | null;
  country: string;
  heard_about?: string | null;
  state_id: number | null;
  state: string | null;
  city_id: number | null;
  location: string | null;
  pincode: string | null;
  interests: string[];
  professional_category: string | null;
  occupation: string | null;
  company: string | null;
  website: string | null;
  linkedin_url: string | null;
  occupation_type: string | null;
  institution: string | null;
  course: string | null;
  graduation_year: number | null;
  bio: string | null;
  is_trusted: boolean;
  is_blocked: boolean;
  is_active: boolean;
  chat_allowed: boolean;
  show_presence: boolean;
  is_private: boolean;
  profile_completion: number;
  last_active_at?: Date | null;
  created_at: Date;
  updated_at: Date;
  password: string;
  refresh_token: string | null;
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------
function stripSensitive(user: UserRow) {
  // eslint-disable-next-line @typescript-eslint/no-unused-vars
  const { password, refresh_token, ...safe } = user;
  return safe;
}

/** Maps a raw DB UserRow (snake_case) to the camelCase shape the frontend expects. */
function toClientUser(user: UserRow) {
  return {
    id:                   user.id,
    email:                user.email,
    userName:             user.user_name,
    displayName:          user.display_name,
    phoneNo:              user.phone_no,
    whatsappNo:           user.whatsapp_no,
    avatar:               user.avatar,
    role:                 user.role,
    roleLevel:            user.role_level,
    countryId:            user.country_id,
    country:              user.country,
    heardAbout:           user.heard_about ?? null,
    stateId:              user.state_id,
    state:                user.state,
    cityId:               user.city_id,
    location:             user.location,
    pincode:              user.pincode,
    interests:            user.interests,
    professionalCategory: user.professional_category,
    occupation:           user.occupation,
    company:              user.company,
    website:              user.website,
    linkedinUrl:          user.linkedin_url,
    occupationType:       user.occupation_type,
    institution:          user.institution,
    course:               user.course,
    graduationYear:       user.graduation_year,
    bio:                  user.bio,
    isTrusted:            user.is_trusted,
    isBlocked:            user.is_blocked,
    isActive:             user.is_active,
    chatAllowed:          user.chat_allowed !== false,
    showPresence:         user.show_presence !== false,
    isPrivate:            !!user.is_private,
    // Derived from the live row, not the stored column (see profile-completion.ts).
    profileCompletion:    calculateProfileCompletion(user),
    profileCompletionBreakdown: getProfileCompletionBreakdown(user),
    createdAt:            String(user.created_at),
    updatedAt:            String(user.updated_at),
  };
}

// ---------------------------------------------------------------------------
// Self-service profile
// ---------------------------------------------------------------------------
export async function getProfile(userId: string) {
  const user = await db('users').where({ id: userId }).first() as UserRow | undefined;
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');

  const memberships = await db('community_members as cm')
    .join('communities as c', 'cm.community_id', 'c.id')
    .where('cm.user_id', userId)
    .select('cm.id', 'cm.community_id', 'cm.joined_at',
      'c.id as c_id', 'c.name as c_name', 'c.description as c_description', 'c.image as c_image');

  const communities = memberships.map((m: Record<string, unknown>) => ({
    id: m['id'],
    communityId: m['community_id'],
    joinedAt: m['joined_at'],
    community: { id: m['c_id'], name: m['c_name'], description: m['c_description'], image: m['c_image'] },
  }));

  // Walks the selected division's parent chain (top-level -> leaf) so the
  // Angular edit form can populate every division dropdown's options from
  // the stored leaf id alone — mirrors business.service.ts's findOne().
  const stateChain = user.state_id ? await getDivisionChain(user.state_id) : [];

  return { ...toClientUser(user), stateChain, communities };
}

export async function updateProfile(userId: string, data: UpdateUserDtoType) {
  const currentUser = await db('users').where({ id: userId }).first() as UserRow | undefined;

  if (data.avatar) await assertOwnsUploads(userId, false, data.avatar, currentUser?.avatar);

  if (data.avatar) {
    const oldAvatar = currentUser?.avatar;
    // Re-saving the current avatar must not delete it.
    if (oldAvatar && oldAvatar !== data.avatar && oldAvatar.startsWith('/uploads/profiles/')) {
      deleteUploadedFile(oldAvatar);
    }
  }

  const updateData: Record<string, unknown> = {};
  if (data.userName !== undefined && data.userName !== currentUser?.user_name) {
    const taken = await whereUserName(db('users'), data.userName).whereNot({ id: userId }).first();
    if (taken) throw new AppError(409, 'Username is already taken', 'USERNAME_ALREADY_TAKEN');
    updateData['user_name'] = data.userName;
  }
  if (data.displayName !== undefined) updateData['display_name'] = data.displayName;
  if (data.whatsappNo !== undefined) updateData['whatsapp_no'] = data.whatsappNo;
  if (data.phoneNo !== undefined) {
    // Phone number is verified via OTP at registration and shown read-only
    // in the profile UI — this mirrors that lock server-side so it can't be
    // changed by calling the API directly either.
    if (currentUser?.phone_no) throw new AppError(400, 'Registered phone number cannot be changed', 'PHONE_NUMBER_CHANGED_ONCE');
    updateData['phone_no'] = data.phoneNo;
  }
  if (data.email !== undefined) {
    if (currentUser?.email) throw new AppError(400, 'Email address cannot be changed once set', 'EMAIL_ADDRESS_CHANGED_ONCE');
    const taken = await whereEmail(db('users'), data.email).whereNot({ id: userId }).first();
    if (taken) throw new AppError(409, 'Email address is already in use by another account', 'EMAIL_ADDRESS_ALREADY_USE');
    updateData['email'] = data.email;
  }
  if (data.bio !== undefined) updateData['bio'] = data.bio;
  if (data.location !== undefined) updateData['location'] = data.location;
  if (data.pincode !== undefined) updateData['pincode'] = data.pincode;
  if (data.interests !== undefined) updateData['interests'] = data.interests;
  if (data.professionalCategory !== undefined) updateData['professional_category'] = data.professionalCategory;
  if (data.avatar !== undefined) updateData['avatar'] = data.avatar;
  if (data.occupation !== undefined) updateData['occupation'] = data.occupation;
  if (data.company !== undefined) updateData['company'] = data.company;
  if (data.website !== undefined) updateData['website'] = data.website;
  if (data.linkedinUrl !== undefined) updateData['linkedin_url'] = data.linkedinUrl;
  if (data.occupationType !== undefined) updateData['occupation_type'] = data.occupationType;
  if (data.institution !== undefined) updateData['institution'] = data.institution;
  if (data.course !== undefined) updateData['course'] = data.course;
  if (data.graduationYear !== undefined) updateData['graduation_year'] = data.graduationYear;

  // Location — country is fixed once registered (mirrors email/phone above)
  // and shown read-only in the profile UI; only state/city beneath it stay
  // editable. State/city are stored as both a real FK (validated against
  // each other and against the postal-code format below) and a denormalized
  // text mirror resolved server-side, exactly like Business. The hierarchy
  // check still validates against the account's real country even though
  // countryId itself is no longer part of the request.
  if (data.countryId !== undefined && currentUser?.country_id) {
    throw new AppError(400, 'Registered country cannot be changed', 'COUNTRY_CHANGED_ONCE');
  }
  if (data.countryId !== undefined || data.stateId !== undefined || data.cityId !== undefined) {
    await validateAddressHierarchy({
      countryId: data.countryId ?? currentUser?.country_id ?? undefined,
      stateId: data.stateId,
      cityId: data.cityId,
      pincode: data.pincode,
    });
  }
  if (data.countryId !== undefined) {
    updateData['country_id'] = data.countryId;
    const country = await db('master_countries').where({ id: data.countryId }).first('name') as { name: string } | undefined;
    if (country) updateData['country'] = country.name;
  }
  if (data.stateId !== undefined) {
    updateData['state_id'] = data.stateId;
    const state = await db('master_states').where({ id: data.stateId }).first('name') as { name: string } | undefined;
    updateData['state'] = state?.name ?? null;
  }
  if (data.cityId !== undefined) {
    updateData['city_id'] = data.cityId;
    const city = await db('master_cities').where({ id: data.cityId }).first('name') as { name: string } | undefined;
    updateData['location'] = city?.name ?? (updateData['location'] as string | null | undefined) ?? null;
  }

  if (Object.keys(updateData).length === 0) throw new AppError(400, 'No update fields provided', 'UPDATE_FIELDS_PROVIDED');

  await db('users').where({ id: userId }).update(updateData);
  const updatedUser = await db('users').where({ id: userId }).first() as UserRow;
  const profileCompletion = calculateProfileCompletion(updatedUser);
  await db('users').where({ id: userId }).update({ profile_completion: profileCompletion });

  const finalUser = await db('users').where({ id: userId }).first() as UserRow;
  await logAudit(userId, 'PROFILE_UPDATE', { fields: Object.keys(updateData) }, 'users', userId);
  return toClientUser(finalUser);
}

// ---------------------------------------------------------------------------
// Admin — list users with full filter support
// ---------------------------------------------------------------------------
export interface GetUsersOptions {
  page:     number;
  limit:    number;
  search?:  string;
  role?:    'ADMIN' | 'USER' | 'SUPER_ADMIN';
  status?:  'active' | 'blocked' | 'deactivated' | 'trusted';
  joined?:  'today' | '7d' | '30d' | '90d';
  country?: string;
  heardAbout?: HeardAbout;
  sortBy?:  'name' | 'email' | 'joined' | 'role';
  sortDir?: 'asc' | 'desc';
}

const USER_SORT_COLUMNS: Record<NonNullable<GetUsersOptions['sortBy']>, string> = {
  name:   'display_name',
  email:  'email',
  joined: 'created_at',
  role:   'role',
};

export async function getUsers(options: GetUsersOptions) {
  const { page, limit, search, role, status, joined, country, heardAbout, sortBy = 'joined', sortDir = 'desc' } = options;
  const offset = (page - 1) * limit;

  function applyFilters(q: ReturnType<typeof db>) {
    if (search) {
      q.where(function () {
        this.whereILike('user_name', `%${escapeLike(search)}%`)
          .orWhereILike('display_name', `%${escapeLike(search)}%`)
          .orWhereILike('email', `%${escapeLike(search)}%`)
          .orWhereILike('phone_no', `%${escapeLike(search)}%`);
      });
    }
    if (role) q.where({ role });
    // Active / Blocked / Deactivated are disjoint, so the three stat cards add up to Total.
    if (status === 'blocked') q.where({ is_blocked: true, is_active: true });
    else if (status === 'active') q.where({ is_blocked: false, is_active: true });
    else if (status === 'deactivated') q.where({ is_active: false });
    else if (status === 'trusted') q.where({ is_trusted: true });
    if (country) q.where({ country });
    if (heardAbout) q.where({ heard_about: heardAbout });
    if (joined) {
      const now = new Date();
      const since = new Date(now);
      if (joined === 'today') since.setHours(0, 0, 0, 0);
      else if (joined === '7d')  since.setDate(now.getDate() - 7);
      else if (joined === '30d') since.setDate(now.getDate() - 30);
      else if (joined === '90d') since.setDate(now.getDate() - 90);
      q.where('created_at', '>=', since);
    }
  }

  const query = db('users').select(
    'id', 'email', 'user_name', 'display_name', 'phone_no', 'avatar',
    'role', 'role_level', 'country_id', 'country', 'heard_about', 'state_id', 'state', 'city_id', 'location', 'pincode',
    'interests', 'professional_category', 'occupation', 'company', 'website', 'linkedin_url', 'bio', 'is_trusted', 'is_blocked',
    'is_active', 'profile_completion', 'created_at', 'updated_at',
  );
  applyFilters(query);

  const countQuery = db('users').count({ total: '*' });
  applyFilters(countQuery);

  // Counts for stat cards (always un-filtered by user filters)
  const [users, [{ total }], [{ active }], [{ blocked }], [{ deactivated }], [{ trusted }], [{ adminCount }]] = await Promise.all([
    query.orderBy(USER_SORT_COLUMNS[sortBy], sortDir).limit(limit).offset(offset),
    countQuery,
    db('users').count({ active: '*' }).where({ is_blocked: false, is_active: true }),
    db('users').count({ blocked: '*' }).where({ is_blocked: true, is_active: true }),
    db('users').count({ deactivated: '*' }).where({ is_active: false }),
    db('users').count({ trusted: '*' }).where({ is_trusted: true }),
    db('users').count({ adminCount: '*' }).whereIn('role', ['ADMIN', 'SUPER_ADMIN']),
  ]);

  return {
    data: (users as UserRow[]).map(toClientUser),
    total: Number(total),
    page,
    limit,
    totalPages: Math.ceil(Number(total) / limit),
    stats: {
      total:      Number(await db('users').count({ c: '*' }).then(r => (r[0] as any).c)),
      active:     Number(active),
      blocked:    Number(blocked),
      deactivated: Number(deactivated),
      trusted:    Number(trusted),
      adminCount: Number(adminCount),
    },
  };
}

// ---------------------------------------------------------------------------
// Members directory — regular (non-admin) users searching other users by
// name + location. Deliberately a SEPARATE query/projection from getUsers()
// above rather than a reused admin path: this one is an ALLOW-list of only
// public-safe fields (no email/phone/role/status), so a field added to the
// admin projection later can never leak here by accident.
// ---------------------------------------------------------------------------
export interface SearchMembersOptions {
  page: number;
  limit: number;
  search?: string;
  countryId?: number;
  stateId?: number;
  cityId?: number;
  excludeUserId?: string;
}

/** Subquery matching users who are in a block with `viewerId` in either direction. */
function blockedWith(viewerId: string) {
  return db('user_blocks as ub')
    .whereRaw('((ub.blocker_id = u.id AND ub.blocked_id = ?) OR (ub.blocked_id = u.id AND ub.blocker_id = ?))', [viewerId, viewerId])
    .select(db.raw('1'));
}

function applyMemberFilters(q: ReturnType<typeof db>, options: SearchMembersOptions): void {
  const { search, countryId, stateId, cityId, excludeUserId } = options;
  q.where('u.is_active', true).andWhere('u.is_blocked', false).andWhere('u.role', 'USER').andWhere('u.chat_allowed', true);
  if (excludeUserId) q.whereNotExists(blockedWith(excludeUserId));
  if (search) {
    q.andWhere(function () {
      this.whereILike('u.display_name', `%${escapeLike(search)}%`).orWhereILike('u.user_name', `%${escapeLike(search)}%`);
    });
  }
  if (countryId) q.andWhere('u.country_id', countryId);
  if (stateId)   q.andWhere('u.state_id', stateId);
  if (cityId)    q.andWhere('u.city_id', cityId);
  if (excludeUserId) q.andWhereNot('u.id', excludeUserId);
}

export async function searchMembers(options: SearchMembersOptions) {
  const { page, limit } = options;
  const offset = (page - 1) * limit;

  const query = db('users as u')
    .leftJoin('master_countries as mc', 'u.country_id', 'mc.id')
    .leftJoin('master_states as ms', 'u.state_id', 'ms.id')
    .leftJoin('master_cities as mci', 'u.city_id', 'mci.id')
    .select(
      'u.id', 'u.display_name', 'u.user_name', 'u.avatar', 'u.occupation', 'u.professional_category',
      'mc.name as country_name', 'ms.name as state_name', 'mci.name as city_name',
    );
  const countQuery = db('users as u').count({ total: '*' });

  applyMemberFilters(query, options);
  applyMemberFilters(countQuery, options);

  // With a search term, rank exact match > prefix match > word-start match > plain
  // contains (the base filter already guarantees every row is at least a "contains"
  // match) before falling back to alphabetical; no search term keeps the old plain
  // alphabetical order since there's no match quality to rank by.
  if (options.search) {
    const esc = escapeLike(options.search);
    query.orderByRaw(
      `CASE
        WHEN LOWER(u.display_name) = LOWER(?) OR LOWER(u.user_name) = LOWER(?) THEN 0
        WHEN u.display_name ILIKE ? OR u.user_name ILIKE ? THEN 1
        WHEN u.display_name ILIKE ? OR u.user_name ILIKE ? THEN 2
        ELSE 3
      END ASC, u.display_name ASC`,
      [options.search, options.search, `${esc}%`, `${esc}%`, `% ${esc}%`, `% ${esc}%`],
    );
  } else {
    query.orderBy('u.display_name', 'asc');
  }

  const [rows, [{ total }]] = await Promise.all([
    query.limit(limit).offset(offset),
    countQuery,
  ]);

  const online = getOnlineUserIds();
  const data = (rows as Array<Record<string, unknown>>).map((r) => ({
    id: r['id'],
    displayName: r['display_name'],
    userName: r['user_name'],
    avatar: r['avatar'],
    occupation: r['occupation'] ?? r['professional_category'] ?? null,
    city: r['city_name'] ?? null,
    state: r['state_name'] ?? null,
    country: r['country_name'] ?? null,
    online: online.has(r['id'] as string),
  }));

  return { data, total: Number(total), page, limit, totalPages: Math.ceil(Number(total) / limit) };
}

export interface ProfileViewer { id: string; role: string }

const notFound = () => new AppError(404, 'Member not found', 'MEMBER_NOT_FOUND');

/**
 * Public profile gate: a block in either direction makes the profile look missing.
 * Viewing yourself is always allowed. (Inactive / admin-blocked accounts are rejected by getMember.)
 */
async function assertProfileVisible(viewer: ProfileViewer, targetId: string): Promise<void> {
  if (viewer.id === targetId) return;
  const blocked = await db('user_blocks')
    .where(function () { this.where({ blocker_id: viewer.id, blocked_id: targetId }).orWhere({ blocker_id: targetId, blocked_id: viewer.id }); })
    .first('blocker_id');
  if (blocked) throw notFound();
}

/** Communities of `targetId` the viewer may see (private ones the viewer can't access never leak). */
function visibleMemberCommunities(viewer: ProfileViewer, targetId: string, viewerCountry: string | null) {
  const q = db('community_members as cm')
    .join('communities as c', 'cm.community_id', 'c.id')
    .where('cm.user_id', targetId);
  if (!isAdminRole(viewer.role)) applyNonAdminVisibilityRestriction(q, 'c.', viewer.id, viewerCountry);
  return q;
}

/**
 * One member's public profile. Explicit allow-list (never toClientUser): email, phone, WhatsApp, pincode,
 * role, last-active and profile-completion are never returned. Inactive / admin-blocked accounts and
 * block pairs look missing.
 */
export async function getMember(id: string, viewer: ProfileViewer) {
  const r = await db('users as u')
    .leftJoin('master_countries as mc', 'u.country_id', 'mc.id')
    .leftJoin('master_states as ms', 'u.state_id', 'ms.id')
    .leftJoin('master_cities as mci', 'u.city_id', 'mci.id')
    .where({ 'u.id': id, 'u.is_active': true, 'u.is_blocked': false })
    .select(
      'u.id', 'u.display_name', 'u.user_name', 'u.avatar', 'u.occupation', 'u.professional_category', 'u.created_at',
      'u.bio', 'u.company', 'u.website', 'u.linkedin_url', 'u.occupation_type', 'u.institution', 'u.course',
      'u.graduation_year', 'u.interests', 'u.is_trusted', 'u.chat_allowed', 'u.is_private',
      'mc.name as country_name', 'ms.name as state_name', 'mci.name as city_name',
    )
    .first() as Record<string, unknown> | undefined;
  if (!r) throw notFound();
  await assertProfileVisible(viewer, id);

  const isSelf = viewer.id === id;
  const viewerCountry = isAdminRole(viewer.role) ? null : await getUserCountry(viewer.id);
  const postsQuery = db('posts as p').join('communities as c', 'p.community_id', 'c.id').where('p.user_id', id).count({ total: '*' });
  if (!isAdminRole(viewer.role)) {
    postsQuery.where('p.status', 'APPROVED');
    applyNonAdminVisibilityRestriction(postsQuery, 'c.', viewer.id, viewerCountry);
  }
  const [[{ total: postCount }], communityRows, blockRow, followCountsResult, myFollowRow, followsMeRow, businessCount, jobCount] = await Promise.all([
    postsQuery,
    visibleMemberCommunities(viewer, id, viewerCountry).select('c.id'),
    isSelf ? Promise.resolve(undefined) : db('user_blocks').where({ blocker_id: viewer.id, blocked_id: id }).first('blocker_id'),
    followCounts(id),
    isSelf ? Promise.resolve(undefined) : getFollowRow(viewer.id, id),
    isSelf ? Promise.resolve(undefined) : getFollowRow(id, viewer.id),
    // Businesses/jobs owned — only ever shown to the owner themselves (the
    // Businesses/Jobs management tabs are self-only), so skip the query otherwise.
    isSelf ? db('businesses').where({ user_id: id }).count({ total: '*' }).then(([r]) => Number(r.total)) : Promise.resolve(0),
    isSelf ? db('jobs').where({ user_id: id }).count({ total: '*' }).then(([r]) => Number(r.total)) : Promise.resolve(0),
  ]);

  return {
    id: r['id'],
    displayName: r['display_name'],
    userName: r['user_name'],
    avatar: r['avatar'],
    occupation: r['occupation'] ?? r['professional_category'] ?? null,
    professionalCategory: r['professional_category'] ?? null,
    bio: r['bio'] ?? null,
    company: r['company'] ?? null,
    website: r['website'] ?? null,
    linkedinUrl: r['linkedin_url'] ?? null,
    occupationType: r['occupation_type'] ?? null,
    institution: r['institution'] ?? null,
    course: r['course'] ?? null,
    graduationYear: r['graduation_year'] ?? null,
    interests: (r['interests'] as string[] | null) ?? [],
    isTrusted: !!r['is_trusted'],
    chatAllowed: r['chat_allowed'] !== false,
    city: r['city_name'] ?? null,
    state: r['state_name'] ?? null,
    country: r['country_name'] ?? null,
    joinedAt: r['created_at'],
    isSelf,
    isBlockedByMe: !!blockRow,
    isPrivate: !!r['is_private'],
    followStatus: myFollowRow?.status ?? 'NONE',
    isFollowing: myFollowRow?.status === 'ACCEPTED',
    followsYou: followsMeRow?.status === 'ACCEPTED',
    stats: { posts: Number(postCount), communities: communityRows.length, businesses: businessCount, jobs: jobCount, ...followCountsResult },
  };
}

/**
 * Settings > Chat. `chatAllowed` off hides the caller from member search/suggestions and blocks new
 * messages. `showPresence` off hides their online/last-seen from others and — reciprocally — hides
 * everyone else's from them (see chat.service.ts's summariseMany/broadcastPresence).
 */
export async function updateChatSettings(userId: string, updates: { chatAllowed?: boolean; showPresence?: boolean }) {
  const patch: Record<string, boolean> = {};
  if (updates.chatAllowed !== undefined) patch['chat_allowed'] = updates.chatAllowed;
  if (updates.showPresence !== undefined) patch['show_presence'] = updates.showPresence;
  const [row] = await db('users').where({ id: userId }).update(patch).returning(['chat_allowed', 'show_presence']) as
    Array<{ chat_allowed: boolean; show_presence: boolean }>;
  if (!row) throw new AppError(404, 'User not found', 'USER_NOT_FOUND');
  if (updates.chatAllowed !== undefined) suggestionCache.clear();
  return { chatAllowed: row.chat_allowed !== false, showPresence: row.show_presence !== false };
}

/** Communities a member belongs to, limited to those the viewer may see. */
export async function getMemberCommunities(id: string, viewer: ProfileViewer, page: number, limit: number) {
  await assertMemberExists(id);
  await assertProfileVisible(viewer, id);
  const country = isAdminRole(viewer.role) ? null : await getUserCountry(viewer.id);
  const base = () => visibleMemberCommunities(viewer, id, country);
  const [rows, [{ total }]] = await Promise.all([
    base()
      .select('c.id', 'c.name', 'c.description', 'c.image', 'c.is_private', 'cm.joined_at')
      .orderBy('cm.joined_at', 'desc').limit(limit).offset((page - 1) * limit),
    base().count({ total: '*' }),
  ]);
  const data = (rows as Array<Record<string, unknown>>).map((c) => ({
    id: c['id'], name: c['name'], description: c['description'] ?? null, image: c['image'] ?? null,
    isPrivate: !!c['is_private'], joinedAt: c['joined_at'],
  }));
  return { data, total: Number(total), page, limit, totalPages: Math.ceil(Number(total) / limit) };
}

async function assertMemberExists(id: string): Promise<void> {
  const u = await db('users').where({ id, is_active: true, is_blocked: false }).first('id');
  if (!u) throw notFound();
}

/**
 * Newest-first timeline of a member's public activity: approved posts, comments on visible posts and
 * community joins. Three bounded queries merged in memory (page*limit rows each), no per-row lookups.
 */
export async function getMemberActivity(id: string, viewer: ProfileViewer, page: number, limit: number) {
  await assertMemberExists(id);
  await assertProfileVisible(viewer, id);
  const take = page * limit;
  const isAdmin = isAdminRole(viewer.role);
  const country = isAdmin ? null : await getUserCountry(viewer.id);
  const blockedByViewer = db('user_blocks').select('blocked_id').where('blocker_id', viewer.id);

  const posts = db('posts as p').join('communities as c', 'p.community_id', 'c.id')
    .where('p.user_id', id).select('p.id', 'p.content', 'p.created_at', 'c.id as community_id', 'c.name as community_name')
    .orderBy('p.created_at', 'desc').limit(take);
  const comments = db('comments as cm').join('posts as p', 'cm.post_id', 'p.id').join('communities as c', 'p.community_id', 'c.id')
    .where('cm.user_id', id).whereNotIn('p.user_id', blockedByViewer)
    .select('cm.id', 'cm.content', 'cm.created_at', 'p.id as post_id', 'c.id as community_id', 'c.name as community_name')
    .orderBy('cm.created_at', 'desc').limit(take);
  const joins = db('community_members as cm').join('communities as c', 'cm.community_id', 'c.id')
    .where('cm.user_id', id).select('c.id as community_id', 'c.name as community_name', 'cm.joined_at as created_at')
    .orderBy('cm.joined_at', 'desc').limit(take);

  if (!isAdmin) {
    posts.where('p.status', 'APPROVED');
    comments.where('p.status', 'APPROVED');
    for (const q of [posts, comments, joins]) applyNonAdminVisibilityRestriction(q, 'c.', viewer.id, country);
  }

  const [p, c, j] = await Promise.all([posts, comments, joins]) as Array<Array<Record<string, unknown>>>;
  const snippet = (s: unknown) => String(s ?? '').slice(0, 200);
  const items = [
    ...p.map((r) => ({ type: 'POST' as const, id: r['id'], text: snippet(r['content']), postId: r['id'], communityId: r['community_id'], communityName: r['community_name'], createdAt: r['created_at'] })),
    ...c.map((r) => ({ type: 'COMMENT' as const, id: r['id'], text: snippet(r['content']), postId: r['post_id'], communityId: r['community_id'], communityName: r['community_name'], createdAt: r['created_at'] })),
    ...j.map((r) => ({ type: 'JOINED' as const, id: `${r['community_id']}`, text: '', postId: null, communityId: r['community_id'], communityName: r['community_name'], createdAt: r['created_at'] })),
  ].sort((a, b) => new Date(b.createdAt as string).getTime() - new Date(a.createdAt as string).getTime());

  const data = items.slice((page - 1) * limit, page * limit);
  return { data, page, limit, hasMore: items.length > page * limit };
}

// ---------------------------------------------------------------------------
// Admin — get single user detail with activity stats
// ---------------------------------------------------------------------------
export async function getUserById(userId: string) {
  const user = await db('users').where({ id: userId }).first() as UserRow | undefined;
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');

  const [[{ posts }], [{ comments }], [{ communities }]] = await Promise.all([
    db('posts').count({ posts: '*' }).where({ user_id: userId }),
    db('comments').count({ comments: '*' }).where({ user_id: userId }),
    db('community_members').count({ communities: '*' }).where({ user_id: userId }),
  ]);

  return {
    ...toClientUser(user),
    // Admin-only: refreshed (at most every 5 min) by the authenticate middleware.
    lastActiveAt: user.last_active_at ? new Date(user.last_active_at).toISOString() : null,
    activity: {
      posts:       Number(posts),
      comments:    Number(comments),
      communities: Number(communities),
    },
  };
}

// ---------------------------------------------------------------------------
// Admin — create user
// ---------------------------------------------------------------------------
export async function adminCreateUser(adminId: string, data: AdminCreateUserDtoType, callerRole: string) {
  // SUPER_ADMIN is seed-only and deliberately excluded from AdminCreateUserDto's
  // role enum — the DTO itself rejects any attempt to request it before this
  // code ever runs. Only a super admin may create an 'ADMIN' account.
  const requestedRole = data.role ?? 'USER';
  if (requestedRole !== 'USER' && callerRole !== 'SUPER_ADMIN') {
    throw new AppError(403, 'Only a super admin can create admin accounts', 'FORBIDDEN_CREATE_ADMIN');
  }

  const existing = await whereUserName(db('users'), data.userName).first();
  if (existing) throw new AppError(409, 'Username is already taken', 'USERNAME_ALREADY_TAKEN_2');

  if (data.email) {
    const emailTaken = await whereEmail(db('users'), data.email).first();
    if (emailTaken) throw new AppError(409, 'Email is already in use', 'EMAIL_ALREADY_USE');
  }

  const hashedPassword = await bcrypt.hash(data.password, 12);

  let countryName = 'United Kingdom';
  if (data.countryId) {
    const country = await db('master_countries').where({ id: data.countryId }).first() as { name: string } | undefined;
    if (country) countryName = country.name;
  }

  const [user] = await db('users').insert({
    user_name:    data.userName,
    display_name: data.displayName,
    email:        data.email ?? null,
    phone_no:     data.phoneNo ?? null,
    password:     hashedPassword,
    role:         requestedRole,
    role_level:   requestedRole === 'ADMIN' ? 100 : 1,
    country_id:   data.countryId ?? null,
    country:      countryName,
    is_active:    true,
  }).returning('*');
  await db('users').where({ id: (user as UserRow).id })
    .update({ profile_completion: calculateProfileCompletion(user as UserRow) });

  await logAudit(adminId, 'USER_CREATED', { createdUser: data.userName, role: requestedRole }, 'users', (user as UserRow).id);

  return toClientUser(user as UserRow);
}

// ---------------------------------------------------------------------------
// Admin — soft delete
// ---------------------------------------------------------------------------
export async function softDeleteUser(adminId: string, userId: string, callerRole: string) {
  const user = await db('users').where({ id: userId }).first() as UserRow | undefined;
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');
  if (user.role === 'SUPER_ADMIN') throw new AppError(403, 'Cannot delete a super admin account', 'DELETE_SUPER_ADMIN_ACCOUNT');
  if (user.role === 'ADMIN' && callerRole !== 'SUPER_ADMIN') throw new AppError(403, 'Cannot delete an admin account', 'DELETE_ADMIN_ACCOUNT');

  await db('users').where({ id: userId }).update({ is_active: false, is_blocked: true, refresh_token: null });
  invalidateAccountState(userId);
  disconnectUser(userId);
  disconnectChatUser(userId);
  disconnectCommunityUser(userId);
  await logAudit(adminId, 'USER_DELETED', { deletedUser: user.user_name }, 'users', userId);
  await notificationsService.create(userId, 'ACCOUNT_DEACTIVATED', 'Your account has been deactivated by an administrator.', undefined, undefined, {});

  return { success: true, message: 'User deactivated' };
}

// ---------------------------------------------------------------------------
// Member-to-member blocking (UGC store requirement) — hides the blocked
// member's posts/comments from the blocker (see posts.service.ts)
// ---------------------------------------------------------------------------
export async function listBlockedMembers(userId: string) {
  const rows = await db('user_blocks as b')
    .join('users as u', 'b.blocked_id', 'u.id')
    .where('b.blocker_id', userId)
    .orderBy('b.created_at', 'desc')
    .select('u.id', 'u.user_name', 'u.display_name', 'u.avatar', 'b.created_at');
  return (rows as Array<Record<string, unknown>>).map((r) => ({
    id: r['id'],
    userName: r['user_name'],
    displayName: r['display_name'],
    avatar: r['avatar'],
    blockedAt: r['created_at'],
  }));
}

export async function blockMember(userId: string, targetId: string) {
  if (userId === targetId) throw new AppError(400, 'You cannot block yourself', 'BLOCK_SELF');
  const target = await db('users').where({ id: targetId }).first('role') as Pick<UserRow, 'role'> | undefined;
  if (!target) throw new AppError(404, 'User not found', 'USER_FOUND');
  if (isAdminRole(target.role)) throw new AppError(400, 'Administrators cannot be blocked', 'BLOCK_ADMIN');

  await db('user_blocks').insert({ blocker_id: userId, blocked_id: targetId }).onConflict(['blocker_id', 'blocked_id']).ignore();
  // A block tears down any follow relationship between the pair, in both directions.
  await db('user_follows')
    .where((b) => b.where({ follower_id: userId, following_id: targetId }).orWhere({ follower_id: targetId, following_id: userId }))
    .delete();
  return { success: true, message: 'User blocked' };
}

export async function unblockMember(userId: string, targetId: string) {
  await db('user_blocks').where({ blocker_id: userId, blocked_id: targetId }).delete();
  return { success: true, message: 'User unblocked' };
}

// ---------------------------------------------------------------------------
// Follows — one-directional, Instagram-style. Private accounts require the
// owner's approval ('PENDING' -> 'ACCEPTED'); public accounts get an
// immediately-'ACCEPTED' row. Admin/super admin accounts are outside the
// follow graph entirely (same rule as blockMember above).
// ---------------------------------------------------------------------------
interface FollowRow {
  follower_id: string;
  following_id: string;
  status: 'PENDING' | 'ACCEPTED';
  created_at: Date;
  responded_at: Date | null;
}

async function getFollowRow(followerId: string, followingId: string): Promise<FollowRow | undefined> {
  return db('user_follows').where({ follower_id: followerId, following_id: followingId }).first() as Promise<FollowRow | undefined>;
}

async function followCounts(userId: string): Promise<{ followers: number; following: number }> {
  const [[{ total: followers }], [{ total: following }]] = await Promise.all([
    db('user_follows').where({ following_id: userId, status: 'ACCEPTED' }).count({ total: '*' }),
    db('user_follows').where({ follower_id: userId, status: 'ACCEPTED' }).count({ total: '*' }),
  ]);
  return { followers: Number(followers), following: Number(following) };
}

/**
 * Owner, an accepted follower, or an admin may see a private account's
 * followers/following lists; a public account's lists are open to anyone
 * who can already view the profile.
 */
async function assertCanViewFollowLists(viewer: ProfileViewer, targetId: string, targetIsPrivate: boolean): Promise<void> {
  if (viewer.id === targetId || isAdminRole(viewer.role) || !targetIsPrivate) return;
  const row = await getFollowRow(viewer.id, targetId);
  if (row?.status !== 'ACCEPTED') throw new AppError(403, "This account's followers are private", 'FOLLOW_LIST_PRIVATE');
}

/** In-app notification + (if the recipient has no live socket) a push, mirroring chat.service.ts's pushIncoming. */
async function sendFollowNotification(
  recipientId: string, actorId: string, type: 'FOLLOW_REQUEST' | 'FOLLOW_ACCEPTED' | 'NEW_FOLLOWER', verb: string,
): Promise<void> {
  const actorName = await getActorName(actorId);
  await notificationsService.create(recipientId, type, `${actorName} ${verb}`, actorId, undefined, { actorName });
  if (!isUserOnline(recipientId)) {
    await sendPushToUser(recipientId, { title: actorName, body: verb, data: { type, userId: actorId } }).catch(() => undefined);
  }
}

export async function followUser(followerId: string, targetId: string) {
  if (followerId === targetId) throw new AppError(400, 'You cannot follow yourself', 'FOLLOW_SELF');

  const target = await db('users').where({ id: targetId, is_active: true, is_blocked: false })
    .first('role', 'is_private') as (Pick<UserRow, 'role'> & { is_private: boolean }) | undefined;
  if (!target) throw new AppError(404, 'User not found', 'USER_FOUND');
  if (isAdminRole(target.role)) throw new AppError(400, 'Administrators cannot be followed', 'FOLLOW_ADMIN');

  const blocked = await db('user_blocks')
    .where((b) => b.where({ blocker_id: followerId, blocked_id: targetId }).orWhere({ blocker_id: targetId, blocked_id: followerId }))
    .first();
  if (blocked) throw new AppError(403, 'Cannot follow this user', 'FOLLOW_BLOCKED');

  const status: 'PENDING' | 'ACCEPTED' = target.is_private ? 'PENDING' : 'ACCEPTED';
  const inserted = await db('user_follows')
    .insert({ follower_id: followerId, following_id: targetId, status })
    .onConflict(['follower_id', 'following_id']).ignore()
    .returning('*') as FollowRow[];

  // Only notify on a genuinely new row — a repeat/raced POST is a silent no-op.
  if (inserted.length > 0) {
    await sendFollowNotification(
      targetId, followerId,
      status === 'PENDING' ? 'FOLLOW_REQUEST' : 'NEW_FOLLOWER',
      status === 'PENDING' ? 'requested to follow you' : 'started following you',
    );
  }

  const row = inserted[0] ?? await getFollowRow(followerId, targetId);
  return { followStatus: row!.status, ...(await followCounts(targetId)) };
}

export async function unfollowUser(followerId: string, targetId: string) {
  await db('user_follows').where({ follower_id: followerId, following_id: targetId }).delete();
  return { followStatus: 'NONE' as const, ...(await followCounts(targetId)) };
}

/** Owner removes someone who follows them — the opposite direction from unfollowUser. */
export async function removeFollower(ownerId: string, followerId: string) {
  await db('user_follows').where({ follower_id: followerId, following_id: ownerId }).delete();
  return { success: true };
}

export async function acceptFollowRequest(ownerId: string, followerId: string) {
  await db.transaction(async (trx) => {
    // Conditional on 'PENDING' so two concurrent accepts can't both succeed/double-notify.
    const flipped = await trx('user_follows')
      .where({ follower_id: followerId, following_id: ownerId, status: 'PENDING' })
      .update({ status: 'ACCEPTED', responded_at: trx.fn.now() });
    if (!flipped) throw new AppError(409, 'Request already actioned', 'FOLLOW_REQUEST_ALREADY_ACTIONED');
  });
  await sendFollowNotification(followerId, ownerId, 'FOLLOW_ACCEPTED', 'accepted your follow request');
  return { followStatus: 'ACCEPTED' as const, ...(await followCounts(ownerId)) };
}

export async function rejectFollowRequest(ownerId: string, followerId: string) {
  const deleted = await db('user_follows').where({ follower_id: followerId, following_id: ownerId, status: 'PENDING' }).delete();
  if (!deleted) throw new AppError(409, 'Request already actioned', 'FOLLOW_REQUEST_ALREADY_ACTIONED');
  return { success: true };
}

export async function getFollowRequests(ownerId: string, page: number, limit: number) {
  const base = () => db('user_follows as f').join('users as u', 'f.follower_id', 'u.id')
    .where({ 'f.following_id': ownerId, 'f.status': 'PENDING' });
  const [rows, [{ total }]] = await Promise.all([
    base().select('u.id', 'u.user_name', 'u.display_name', 'u.avatar', 'f.created_at')
      .orderBy('f.created_at', 'desc').limit(limit).offset((page - 1) * limit),
    base().count({ total: '*' }),
  ]);
  const data = (rows as Array<Record<string, unknown>>).map((r) => ({
    id: r['id'], userName: r['user_name'], displayName: r['display_name'], avatar: r['avatar'], requestedAt: r['created_at'],
  }));
  return { data, total: Number(total), page, limit, totalPages: Math.ceil(Number(total) / limit) };
}

async function listFollowSide(
  side: 'followers' | 'following', targetId: string, viewer: ProfileViewer, page: number, limit: number, search?: string,
) {
  const target = await db('users').where({ id: targetId }).first('is_private') as { is_private: boolean } | undefined;
  if (!target) throw notFound();
  await assertProfileVisible(viewer, targetId);
  await assertCanViewFollowLists(viewer, targetId, target.is_private);

  const joinCol = side === 'followers' ? 'follower_id' : 'following_id';
  const filterCol = side === 'followers' ? 'following_id' : 'follower_id';
  const base = () => {
    const q = db('user_follows as f')
      .join('users as u', `f.${joinCol}`, 'u.id')
      .where(`f.${filterCol}`, targetId).andWhere('f.status', 'ACCEPTED')
      .andWhere('u.is_active', true).andWhere('u.is_blocked', false);
    if (search) q.andWhere((b) => b.whereILike('u.display_name', `%${escapeLike(search)}%`).orWhereILike('u.user_name', `%${escapeLike(search)}%`));
    return q;
  };
  const [rows, [{ total }], myFollows] = await Promise.all([
    base().select('u.id', 'u.user_name', 'u.display_name', 'u.avatar').orderBy('f.created_at', 'desc').limit(limit).offset((page - 1) * limit),
    base().count({ total: '*' }),
    db('user_follows').where({ follower_id: viewer.id, status: 'ACCEPTED' }).select('following_id'),
  ]);
  const followingSet = new Set((myFollows as Array<{ following_id: string }>).map((r) => r.following_id));
  const data = (rows as Array<Record<string, unknown>>).map((r) => ({
    id: r['id'], userName: r['user_name'], displayName: r['display_name'], avatar: r['avatar'],
    isFollowing: followingSet.has(r['id'] as string),
  }));
  return { data, total: Number(total), page, limit, totalPages: Math.ceil(Number(total) / limit) };
}

export const getFollowers = (targetId: string, viewer: ProfileViewer, page: number, limit: number, search?: string) =>
  listFollowSide('followers', targetId, viewer, page, limit, search);

export const getFollowing = (targetId: string, viewer: ProfileViewer, page: number, limit: number, search?: string) =>
  listFollowSide('following', targetId, viewer, page, limit, search);

export async function setPrivateAccount(userId: string, isPrivate: boolean) {
  await db('users').where({ id: userId }).update({ is_private: isPrivate });
  if (!isPrivate) {
    // Switching to public: nobody should be stuck pending forever with no way to be approved.
    const pending = await db('user_follows').where({ following_id: userId, status: 'PENDING' }).select('follower_id') as
      Array<{ follower_id: string }>;
    if (pending.length > 0) {
      await db('user_follows').where({ following_id: userId, status: 'PENDING' })
        .update({ status: 'ACCEPTED', responded_at: db.fn.now() });
      await Promise.all(pending.map((r) => sendFollowNotification(r.follower_id, userId, 'FOLLOW_ACCEPTED', 'accepted your follow request')));
    }
  }
  return { isPrivate };
}

// ---------------------------------------------------------------------------
// Permanent deletion — self-service (store requirement) + ops script
// ---------------------------------------------------------------------------
/** Maps a stored "/uploads/..." path or URL to the object it names; null if it is not one of our uploads. */
function toUploadRef(url: string | null | undefined): ObjectRef | null {
  const match = url ? /\/uploads\/(.+)$/.exec(url) : null;
  return match ? publicRefFromPath(`/uploads/${match[1]}`) : null;
}

/**
 * Hard-deletes ONE user and everything that cascades from them. All FKs to
 * users are ON DELETE CASCADE (or SET NULL), so content the user created
 * (posts, communities, businesses, events, jobs, ...) goes too; audit_logs has
 * no FK and is kept. Admin accounts are refused. Uploaded files are removed
 * best effort after the row is gone.
 */
export async function deleteUserPermanently(userId: string): Promise<void> {
  const user = await db('users').where({ id: userId }).first('id', 'role', 'avatar') as
    Pick<UserRow, 'id' | 'role' | 'avatar'> | undefined;
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');
  if (isAdminRole(user.role)) throw new AppError(403, 'Cannot delete an admin account', 'DELETE_ADMIN_ACCOUNT');

  const student = await db('student_profiles').where({ user_id: userId }).first('photo_url').catch(() => undefined);
  const files = [toUploadRef(user.avatar), toUploadRef(student?.photo_url)]
    .filter((ref): ref is ObjectRef => !!ref);

  await db.transaction(async (trx) => {
    await trx('users').where({ id: userId }).delete();
  });

  // The row is gone: drop the cached account state and live sockets so a still-valid token stops working at once.
  invalidateAccountState(userId);
  disconnectUser(userId);
  disconnectChatUser(userId);
  disconnectCommunityUser(userId);

  const logFailure = (err: unknown) =>
    console.error(`[Storage] Could not remove files of deleted user ${userId}:`, err instanceof Error ? err.message : err);
  for (const ref of files) await storage.delete(ref).catch(logFailure);
  await storage.deletePrefix('private', `student-verification/${userId}/`).catch(logFailure);
}

/** DELETE /api/users/me — the signed-in user permanently deletes their own account. */
export async function deleteOwnAccount(userId: string) {
  const user = await db('users').where({ id: userId }).first('user_name', 'role') as
    Pick<UserRow, 'user_name' | 'role'> | undefined;
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');
  if (isAdminRole(user.role)) throw new AppError(403, 'Admin accounts cannot be deleted from the app', 'DELETE_ADMIN_ACCOUNT');

  await deleteUserPermanently(userId);
  await logAudit(userId, 'ACCOUNT_SELF_DELETED', { deletedUser: user.user_name }, 'users', userId);
  return { success: true, message: 'Your account and its data have been permanently deleted' };
}

// ---------------------------------------------------------------------------
// Self-service — change password
// ---------------------------------------------------------------------------
export async function changeOwnPassword(userId: string, data: ChangePasswordDtoType) {
  const user = await db('users').where({ id: userId }).first('id', 'password') as
    Pick<UserRow, 'id' | 'password'> | undefined;
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');
  // Google-only accounts have no password to change.
  if (!user.password) {
    throw new AppError(400, 'This account signs in with Google and has no password to change.', 'ACCOUNT_USES_GOOGLE_SIGN');
  }
  // 400, not 401: a 401 makes clients try to refresh the session or sign out.
  if (!(await bcrypt.compare(data.currentPassword, user.password))) {
    throw new AppError(400, 'Your current password is incorrect', 'INVALID_CURRENT_PASSWORD');
  }

  await db('users').where({ id: userId }).update({ password: await bcrypt.hash(data.newPassword, 12) });
  await logAudit(userId, 'PASSWORD_CHANGED', {}, 'users', userId);
  return { success: true, message: 'Your password has been changed' };
}

// ---------------------------------------------------------------------------
// Admin — reset password
// ---------------------------------------------------------------------------
export async function adminResetPassword(adminId: string, userId: string, data: AdminResetPasswordDtoType, callerRole: string) {
  const user = await db('users').where({ id: userId }).first() as UserRow | undefined;
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');

  // Nobody — not even a super admin — resets another super admin's password.
  if (user.role === 'SUPER_ADMIN' && userId !== adminId) {
    throw new AppError(403, 'Cannot reset the password of a super admin', 'RESET_SUPER_ADMIN_PASSWORD');
  }
  // One admin must not be able to take over another admin's account; only a super admin can.
  if (user.role === 'ADMIN' && userId !== adminId && callerRole !== 'SUPER_ADMIN') {
    throw new AppError(403, 'Cannot reset the password of another admin', 'RESET_ADMIN_PASSWORD');
  }

  const hashed = await bcrypt.hash(data.newPassword, 12);
  // Clearing the refresh token ends any session started with the old password.
  await db('users').where({ id: userId }).update({ password: hashed, refresh_token: null });
  invalidateAccountState(userId);
  disconnectUser(userId);
  disconnectChatUser(userId);
  disconnectCommunityUser(userId);
  await logAudit(adminId, 'PASSWORD_RESET', { targetUser: user.user_name }, 'users', userId);
  await notificationsService.create(
    userId, 'PASSWORD_RESET_BY_ADMIN',
    "Your password was reset by an administrator. If you didn't expect this, contact support.",
  );

  return { success: true, message: 'Password reset successfully' };
}

// ---------------------------------------------------------------------------
// Admin — change role (promote USER -> ADMIN / demote ADMIN -> USER)
// ---------------------------------------------------------------------------
export async function changeUserRole(adminId: string, userId: string, data: ChangeUserRoleDtoType, callerRole: string) {
  // Only a super admin may promote/demote — the router also gates this, but every other
  // tier-guarded action in this file re-checks callerRole, so this stays consistent.
  if (callerRole !== 'SUPER_ADMIN') throw new AppError(403, 'Only a super admin can change user roles', 'FORBIDDEN_CHANGE_ROLE');

  const user = await db('users').where({ id: userId }).first() as UserRow | undefined;
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');

  // SUPER_ADMIN is seed-only and immutable via the API — on either side of this action.
  if (user.role === 'SUPER_ADMIN') throw new AppError(403, 'Cannot change the role of a super admin', 'CHANGE_SUPER_ADMIN_ROLE');
  if (user.role === data.role) throw new AppError(409, `User already has the role ${data.role}`, 'ROLE_ALREADY_SET');
  if (data.role === 'ADMIN' && !user.email) {
    throw new AppError(400, 'Add an email address to this account before making it an admin', 'ADMIN_EMAIL_REQUIRED');
  }

  const [updated] = await db('users').where({ id: userId })
    .update({ role: data.role, role_level: data.role === 'ADMIN' ? 100 : 1 })
    .returning(['id', 'user_name', 'display_name', 'role', 'role_level']);

  invalidateAccountState(userId);
  disconnectUser(userId);
  disconnectChatUser(userId);
  disconnectCommunityUser(userId);
  await logAudit(adminId, 'ROLE_CHANGED', { targetUser: user.user_name, from: user.role, to: data.role }, 'users', userId);
  await notificationsService.create(
    userId, 'ROLE_CHANGED',
    data.role === 'ADMIN'
      ? "You've been made an administrator."
      : 'Your administrator access has been removed.',
  );

  return {
    id:          updated.id,
    userName:    updated.user_name,
    displayName: updated.display_name,
    role:        updated.role,
    roleLevel:   updated.role_level,
  };
}

// ---------------------------------------------------------------------------
// Admin — audit log
// ---------------------------------------------------------------------------
export async function getAuditLogs(
  callerRole: string,
  opts: { page: number; limit: number; action?: string; userId?: string; scope?: 'all' | 'admin' },
) {
  // Admins may read one user's history (the user drawer); the full trail is Super Admin only.
  if (!opts.userId && callerRole !== 'SUPER_ADMIN') {
    throw new AppError(403, 'Only a super admin can view the full audit log', 'FORBIDDEN_AUDIT_LOG');
  }
  return listAuditLogs({ page: opts.page, limit: opts.limit, action: opts.action, targetUserId: opts.userId, scope: opts.scope });
}

// ---------------------------------------------------------------------------
// Super Admin — user data export (CSV). The export itself is audited.
// ---------------------------------------------------------------------------
export const USER_EXPORT_MAX_ROWS = 50_000;

export async function exportUsers(adminId: string, options: Omit<GetUsersOptions, 'page' | 'limit'>) {
  const { data, total } = await getUsers({ ...options, page: 1, limit: USER_EXPORT_MAX_ROWS });
  const rows = data as any[];
  const status = (u: any) => (u.isActive === false ? 'Deactivated' : u.isBlocked ? 'Blocked' : 'Active');
  const csv = toCsv(
    ['ID', 'Display name', 'Username', 'Email', 'Phone', 'Role', 'Status', 'Trusted', 'Country', 'Heard about', 'Profile completion %', 'Joined (UTC)'],
    rows.map((u) => [
      u.id, u.displayName, u.userName, u.email ?? '', u.phoneNo ?? '', u.role, status(u),
      u.isTrusted ? 'Yes' : 'No', u.country ?? '', heardAboutLabel(u.heardAbout), u.profileCompletion,
      u.createdAt ? new Date(u.createdAt).toISOString() : '',
    ]),
  );
  await logAudit(adminId, 'USER_DATA_EXPORTED', {
    rows: rows.length, total, filters: options,
  }, 'users');
  return csv;
}

// ---------------------------------------------------------------------------
// Admin — broadcast notification
// ---------------------------------------------------------------------------
export async function broadcastNotification(adminId: string, data: BroadcastNotificationDtoType) {
  let userIds: string[] = [];

  if (data.recipient === 'all') {
    const rows = await db('users').where({ is_active: true }).select('id');
    userIds = rows.map((r: { id: string }) => r.id);
  } else if (data.recipient === 'role' && data.role) {
    const rows = await db('users').where({ role: data.role, is_active: true }).select('id');
    userIds = rows.map((r: { id: string }) => r.id);
  } else if (data.recipient === 'user' && data.userId) {
    userIds = [data.userId];
  }

  if (userIds.length === 0) throw new AppError(400, 'No recipients found', 'RECIPIENTS_FOUND');

  // Routed through notificationsService.create() (not a raw bulk insert) so
  // each recipient also gets the real-time Socket.IO push, same as every
  // other notification in the app.
  await Promise.all(
    userIds.map((uid) => notificationsService.create(uid, data.type, data.message)),
  );
  await logAudit(adminId, 'NOTIFICATION_SENT', {
    recipient: data.recipient, count: userIds.length, type: data.type,
  }, 'notifications');

  return { success: true, sent: userIds.length };
}

// ---------------------------------------------------------------------------
// Block / Unblock / Trust / Untrust  (unchanged except logAudit additions)
// ---------------------------------------------------------------------------
export async function blockUser(userId: string, adminId?: string, callerRole?: string) {
  const user = await db('users').where({ id: userId }).first() as UserRow | undefined;
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');

  if (user.role === 'SUPER_ADMIN') throw new AppError(403, 'Cannot block a super admin account', 'BLOCK_SUPER_ADMIN_ACCOUNT');
  if (user.role === 'ADMIN' && callerRole !== 'SUPER_ADMIN') throw new AppError(403, 'Cannot block an admin account', 'BLOCK_ADMIN_ACCOUNT');

  const [updated] = await db('users').where({ id: userId }).update({ is_blocked: true, refresh_token: null })
    .returning(['id', 'email', 'user_name', 'display_name', 'is_blocked']);

  invalidateAccountState(userId);
  disconnectUser(userId);
  disconnectChatUser(userId);
  disconnectCommunityUser(userId);
  if (adminId) await logAudit(adminId, 'USER_BLOCKED', { targetUser: user.user_name }, 'users', userId);
  await notificationsService.create(userId, 'USER_BLOCKED', 'Your account has been blocked by an administrator.');

  return { id: updated.id, email: updated.email, userName: updated.user_name, displayName: updated.display_name, isBlocked: updated.is_blocked };
}

export async function unblockUser(userId: string, adminId?: string, callerRole?: string) {
  const user = await db('users').where({ id: userId }).first() as UserRow | undefined;
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');

  // Same tier rules as blockUser: an admin can't undo what was done to another admin.
  if (user.role === 'SUPER_ADMIN' && callerRole !== 'SUPER_ADMIN') throw new AppError(403, 'Cannot change a super admin account', 'UNBLOCK_SUPER_ADMIN_ACCOUNT');
  if (user.role === 'ADMIN' && callerRole !== 'SUPER_ADMIN') throw new AppError(403, 'Cannot unblock an admin account', 'UNBLOCK_ADMIN_ACCOUNT');

  // Unblocking also restores a deactivated account (deactivation sets both flags),
  // which is what the "can be reversed later" deactivation prompt promises.
  const reactivated = user.is_active === false;
  const [updated] = await db('users').where({ id: userId }).update({ is_blocked: false, is_active: true })
    .returning(['id', 'email', 'user_name', 'display_name', 'is_blocked', 'is_active']);

  invalidateAccountState(userId);
  if (adminId) await logAudit(adminId, 'USER_UNBLOCKED', { targetUser: user.user_name, reactivated }, 'users', userId);
  await notificationsService.create(userId, 'USER_UNBLOCKED', 'Your account has been unblocked. Welcome back!');

  return { id: updated.id, email: updated.email, userName: updated.user_name, displayName: updated.display_name, isBlocked: updated.is_blocked, isActive: updated.is_active };
}

/** Trusted is a member badge only; staff accounts are outside it. */
function assertTrustTarget(user: { role: string } | undefined): void {
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');
  if (isAdminRole(user.role)) throw new AppError(400, 'Trusted status applies to member accounts only', 'TRUST_STAFF_ACCOUNT');
}

export async function trustUser(userId: string, adminId?: string) {
  const user = await db('users').where({ id: userId }).first();
  assertTrustTarget(user);

  const [updated] = await db('users').where({ id: userId }).update({ is_trusted: true })
    .returning(['id', 'email', 'user_name', 'display_name', 'is_trusted']);

  if (adminId) await logAudit(adminId, 'TRUST_GRANTED', { targetUser: updated.user_name }, 'users', userId);
  await notificationsService.create(userId, 'TRUST_GRANTED', "You've been granted trusted status!");

  return { id: updated.id, email: updated.email, userName: updated.user_name, displayName: updated.display_name, isTrusted: updated.is_trusted };
}

export async function untrustUser(userId: string, adminId?: string) {
  const user = await db('users').where({ id: userId }).first();
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');

  const [updated] = await db('users').where({ id: userId }).update({ is_trusted: false })
    .returning(['id', 'email', 'user_name', 'display_name', 'is_trusted']);

  if (adminId) await logAudit(adminId, 'TRUST_REVOKED', { targetUser: updated.user_name }, 'users', userId);
  await notificationsService.create(userId, 'TRUST_REVOKED', 'Your trusted status has been revoked.');

  return { id: updated.id, email: updated.email, userName: updated.user_name, displayName: updated.display_name, isTrusted: updated.is_trusted };
}

// ---------------------------------------------------------------------------
// Dashboard stats
// ---------------------------------------------------------------------------
export async function getDashboardStats(userId: string, role: string) {
  if (isAdminRole(role)) {
    const [
      [{ total: totalUsers }], [{ total: totalCommunities }], [{ total: totalPosts }],
      [{ total: pendingPosts }], [{ total: totalBusinesses }], [{ total: totalEvents }],
      [{ total: totalJobs }], [{ total: blockedUsers }],
      [{ total: pendingUserVerification }], [{ total: pendingBusinessVerification }],
      [{ total: pendingJobApproval }], [{ total: reportsToReview }], [{ total: communityEmergencyRequests }],
      [{ total: pendingCommunityApproval }], [{ total: totalStudents }],
      [{ total: pendingEventApproval }],
      [{ total: activeToday }], [{ total: activeWeek }], [{ total: activeMonth }],
      [{ total: pendingStudentVerification }],
      recentUsers, recentPosts, recentBusinesses, recentEvents, recentJobs,
    ] = await Promise.all([
      db('users').count({ total: '*' }),
      // Rejected communities are hidden from the admin list, so they are not counted here either.
      db('communities').whereNot({ status: 'REJECTED' }).count({ total: '*' }),
      db('posts').count({ total: '*' }),
      db('posts').where({ status: 'PENDING' }).count({ total: '*' }),
      db('businesses').count({ total: '*' }),
      db('events').count({ total: '*' }),
      db('jobs').count({ total: '*' }),
      db('users').where({ is_blocked: true, is_active: true }).count({ total: '*' }),
      db('users').where({ verification_status: 'PENDING' }).count({ total: '*' }),
      db('businesses').where({ status: 'PENDING' }).count({ total: '*' }),
      db('jobs').where({ status: 'PENDING' }).count({ total: '*' }),
      db('reports').where({ status: 'PENDING' }).count({ total: '*' }),
      db('posts').where({ type: 'EMERGENCY', status: 'APPROVED' }).count({ total: '*' }),
      // PENDING + NEEDS_INFO, matching the Approval page's Community tab badge (communities countPending)
      db('communities').whereIn('status', ['PENDING', 'NEEDS_INFO']).count({ total: '*' }),
      // Student Connect registrations (every submitted profile, pending or verified)
      db('student_profiles').count({ total: '*' }),
      // Matches the Approval page's Events tab badge (events countPending)
      db('events').where({ status: 'PENDING' }).count({ total: '*' }),
      // Active users — last_active_at is refreshed by authenticate() on every signed-in request
      db('users').where('last_active_at', '>=', db.raw("NOW() - INTERVAL '1 day'")).count({ total: '*' }),
      db('users').where('last_active_at', '>=', db.raw("NOW() - INTERVAL '7 days'")).count({ total: '*' }),
      db('users').where('last_active_at', '>=', db.raw("NOW() - INTERVAL '30 days'")).count({ total: '*' }),
      // Matches the Student Connect verification queue's own count
      db('student_profiles').where('verification_status', 'pending').count({ total: '*' }),
      db('users').select('id', 'display_name', 'user_name', 'created_at').orderBy('created_at', 'desc').limit(5),
      db('posts as p').join('users as u', 'p.user_id', 'u.id').join('communities as c', 'p.community_id', 'c.id')
        .select('p.id', 'p.type', 'p.status', 'p.created_at', 'u.display_name', 'u.user_name', 'c.name as community_name')
        .orderBy('p.created_at', 'desc').limit(5),
      db('businesses as b').join('users as u', 'b.user_id', 'u.id')
        .select('b.id', 'b.name', 'b.created_at', 'u.display_name', 'u.user_name').orderBy('b.created_at', 'desc').limit(5),
      db('events as e').join('users as u', 'e.user_id', 'u.id')
        .select('e.id', 'e.title', 'e.created_at', 'u.display_name', 'u.user_name').orderBy('e.created_at', 'desc').limit(5),
      db('jobs as j').join('users as u', 'j.user_id', 'u.id')
        .select('j.id', 'j.title', 'j.created_at', 'u.display_name', 'u.user_name').orderBy('j.created_at', 'desc').limit(5),
    ]);

    type ActivityItem = { type: string; userName: string; message: string; createdAt: Date };
    const activity: ActivityItem[] = [
      ...(recentUsers as any[]).map((u) => ({ type: 'user', userName: u.display_name || u.user_name || 'User', message: `New user registered: ${u.display_name || u.user_name}`, createdAt: u.created_at })),
      ...(recentPosts as any[]).map((p) => ({ type: p.status === 'PENDING' ? 'pending_post' : p.type === 'EMERGENCY' ? 'emergency_post' : 'post', userName: p.display_name ?? p.user_name ?? 'User', message: `${p.type} post in "${p.community_name}" by ${p.display_name ?? p.user_name}`, createdAt: p.created_at })),
      ...(recentBusinesses as any[]).map((b) => ({ type: 'business', userName: b.display_name ?? b.user_name ?? 'User', message: `New business: "${b.name}" by ${b.display_name ?? b.user_name}`, createdAt: b.created_at })),
      ...(recentEvents as any[]).map((e) => ({ type: 'event', userName: e.display_name ?? e.user_name ?? 'User', message: `New event: "${e.title}" by ${e.display_name ?? e.user_name}`, createdAt: e.created_at })),
      ...(recentJobs as any[]).map((j) => ({ type: 'job', userName: j.display_name ?? j.user_name ?? 'User', message: `New job: "${j.title}" by ${j.display_name ?? j.user_name}`, createdAt: j.created_at })),
    ].sort((a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime()).slice(0, 10);

    return {
      totalUsers: Number(totalUsers), totalCommunities: Number(totalCommunities),
      totalPosts: Number(totalPosts), pendingPosts: Number(pendingPosts),
      totalBusinesses: Number(totalBusinesses), totalEvents: Number(totalEvents),
      totalJobs: Number(totalJobs), blockedUsers: Number(blockedUsers),
      pendingUserVerification: Number(pendingUserVerification),
      pendingBusinessVerification: Number(pendingBusinessVerification),
      pendingJobApproval: Number(pendingJobApproval),
      pendingCommunityApproval: Number(pendingCommunityApproval),
      totalStudents: Number(totalStudents),
      pendingEventApproval: Number(pendingEventApproval),
      activeToday: Number(activeToday),
      activeWeek: Number(activeWeek),
      activeMonth: Number(activeMonth),
      pendingStudentVerification: Number(pendingStudentVerification),
      reportsToReview: Number(reportsToReview),
      communityEmergencyRequests: Number(communityEmergencyRequests),
      recentActivity: activity,
      // Admin dashboard's "New members" panel
      newestUsers: (recentUsers as any[]).slice(0, 3).map((u) => ({
        id: u.id, displayName: u.display_name, userName: u.user_name, createdAt: u.created_at,
      })),
    };
  }

  const [[{ total: joinedCommunities }], [{ total: userPosts }], [{ total: userBusinesses }], [{ total: userEvents }], [{ total: userJobs }]] = await Promise.all([
    db('community_members').where({ user_id: userId }).count({ total: '*' }),
    db('posts').where({ user_id: userId }).count({ total: '*' }),
    db('businesses').where({ user_id: userId }).count({ total: '*' }),
    db('events').where({ user_id: userId }).count({ total: '*' }),
    db('jobs').where({ user_id: userId }).count({ total: '*' }),
  ]);

  return {
    joinedCommunities: Number(joinedCommunities), userPosts: Number(userPosts),
    userBusinesses: Number(userBusinesses), userEvents: Number(userEvents), userJobs: Number(userJobs),
  };
}

// ---------------------------------------------------------------------------
// Chart data — daily counts for users, communities, posts over a date range
// (defaults to the last 7 days when no range is given)
// ---------------------------------------------------------------------------
const CHART_MAX_RANGE_DAYS = 90;

export async function getChartData(from?: string, to?: string) {
  const toDate = to ? new Date(to + 'T00:00:00.000Z') : new Date();
  const fromDate = from
    ? new Date(from + 'T00:00:00.000Z')
    : new Date(new Date().setDate(new Date().getDate() - 6));

  if (Number.isNaN(fromDate.getTime()) || Number.isNaN(toDate.getTime())) {
    throw new AppError(400, 'Invalid date range', 'INVALID_DATE_RANGE');
  }
  if (fromDate > toDate) throw new AppError(400, '"from" date must be before "to" date', 'FROM_DATE_MUST_BEFORE');

  // Build the inclusive list of days between fromDate and toDate, each as YYYY-MM-DD
  const days: string[] = [];
  for (const d = new Date(fromDate); d <= toDate; d.setDate(d.getDate() + 1)) {
    days.push(d.toISOString().slice(0, 10));
  }
  if (days.length > CHART_MAX_RANGE_DAYS) {
    throw new AppError(400, `Date range cannot exceed ${CHART_MAX_RANGE_DAYS} days`, 'DATE_RANGE_TOO_LARGE');
  }

  const startDate = days[0] + 'T00:00:00.000Z';
  const endDate = days[days.length - 1] + 'T23:59:59.999Z';

  const [userRows, communityRows, postRows, [{ upcoming }], [{ past }], [{ active: bizActive }], [{ total: bizTotal }], [{ active: jobActive }], [{ total: jobTotal }]] = await Promise.all([
    db('users')
      .select(db.raw("DATE(created_at) as day"), db.raw('COUNT(*) as count'))
      .whereBetween('created_at', [startDate, endDate])
      .groupByRaw('DATE(created_at)')
      .orderBy('day'),
    db('communities')
      .select(db.raw("DATE(created_at) as day"), db.raw('COUNT(*) as count'))
      .whereBetween('created_at', [startDate, endDate])
      .groupByRaw('DATE(created_at)')
      .orderBy('day'),
    db('posts')
      .select(db.raw("DATE(created_at) as day"), db.raw('COUNT(*) as count'))
      .whereBetween('created_at', [startDate, endDate])
      .groupByRaw('DATE(created_at)')
      .orderBy('day'),
    // Same start-instant rule as the events list (event time + timezone), so the
    // dashboard and the Events page agree on what is upcoming.
    db('events').whereRaw(`${eventStartInstantSql('')} >= NOW()`).count({ upcoming: '*' }),
    db('events').whereRaw(`${eventStartInstantSql('')} < NOW()`)
      .whereRaw(`${eventStartInstantSql('')} >= NOW() - INTERVAL '30 days'`).count({ past: '*' }),
    db('businesses').where({ is_active: true }).count({ active: '*' }),
    db('businesses').count({ total: '*' }),
    db('jobs').where({ is_active: true }).count({ active: '*' }),
    db('jobs').count({ total: '*' }),
  ]);

  // Build a map keyed by date string for fast lookup, then fill all 7 days
  const toMap = (rows: { day: string; count: string }[]) =>
    Object.fromEntries(rows.map(r => [r.day.toString().slice(0, 10), Number(r.count)]));

  const userMap      = toMap(userRows      as any[]);
  const communityMap = toMap(communityRows as any[]);
  const postMap      = toMap(postRows      as any[]);

  return {
    labels:          days,
    users:           days.map(d => userMap[d]      ?? 0),
    communities:     days.map(d => communityMap[d] ?? 0),
    posts:           days.map(d => postMap[d]       ?? 0),
    eventsUpcoming:  Number(upcoming),
    eventsPast30d:   Number(past),
    businessActive:  Number(bizActive),
    businessTotal:   Number(bizTotal),
    jobActive:       Number(jobActive),
    jobTotal:        Number(jobTotal),
  };
}
type Suggestion = {
  id: unknown; displayName: unknown; userName: unknown; avatar: unknown; occupation: unknown; sharedCommunities: number;
};
// Suggestions barely change minute to minute but cost a scan of the user table, so keep each page briefly.
const SUGGESTION_TTL_MS = 60_000;
const SUGGESTION_CACHE_MAX = 500;
const suggestionCache = new Map<string, { at: number; rows: Suggestion[] }>();

/**
 * People the viewer may want to message: active, non-admin members they have no conversation with,
 * not blocked either way, ranked by communities in common and then by recent activity.
 */
export async function getMemberSuggestions(viewerId: string, limit: number, offset: number) {
  const key = `${viewerId}:${limit}:${offset}`;
  const hit = suggestionCache.get(key);
  let rows = hit && Date.now() - hit.at < SUGGESTION_TTL_MS ? hit.rows : null;

  if (!rows) {
    // Resolve the (small) exclusion list up front so the main query is a plain NOT IN, not a correlated lookup per user.
    const [chats, blocks] = await Promise.all([
      db('chat_conversations')
        .whereNotNull('last_message_at')
        .where((b) => b.where('user_a_id', viewerId).orWhere('user_b_id', viewerId))
        .select('user_a_id', 'user_b_id') as Promise<Array<{ user_a_id: string; user_b_id: string }>>,
      db('user_blocks')
        .where((b) => b.where('blocker_id', viewerId).orWhere('blocked_id', viewerId))
        .select('blocker_id', 'blocked_id') as Promise<Array<{ blocker_id: string; blocked_id: string }>>,
    ]);
    const excluded = new Set<string>([viewerId]);
    for (const c of chats) { excluded.add(c.user_a_id); excluded.add(c.user_b_id); }
    for (const b of blocks) { excluded.add(b.blocker_id); excluded.add(b.blocked_id); }

    const raw = await db('users as u')
      .leftJoin('community_members as cm', function () {
        this.on('cm.user_id', 'u.id').andOn(
          db.raw('cm.community_id IN (SELECT community_id FROM community_members WHERE user_id = ?)', [viewerId]),
        );
      })
      .where('u.is_active', true)
      .andWhere('u.is_blocked', false)
      .andWhere('u.role', 'USER')
      .andWhere('u.chat_allowed', true)
      .whereNotIn('u.id', [...excluded])
      .groupBy('u.id')
      .select('u.id', 'u.display_name', 'u.user_name', 'u.avatar', 'u.occupation', 'u.professional_category')
      .count({ shared: 'cm.id' })
      .orderBy([{ column: 'shared', order: 'desc' }, { column: 'u.last_active_at', order: 'desc', nulls: 'last' }, { column: 'u.display_name' }])
      .limit(limit)
      .offset(offset) as unknown as Array<Record<string, unknown>>;

    rows = raw.map((r) => ({
      id: r['id'],
      displayName: r['display_name'],
      userName: r['user_name'],
      avatar: r['avatar'],
      occupation: r['occupation'] ?? r['professional_category'] ?? null,
      sharedCommunities: Number(r['shared'] ?? 0),
    }));
    if (suggestionCache.size >= SUGGESTION_CACHE_MAX) suggestionCache.delete(suggestionCache.keys().next().value as string);
    suggestionCache.set(key, { at: Date.now(), rows });
  }

  // Presence is live, so it is added after the cache.
  const online = getOnlineUserIds();
  return rows.map((r) => ({ ...r, online: online.has(r.id as string) }));
}
