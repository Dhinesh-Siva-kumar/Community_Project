import db from '../../config/db';
import type { Knex } from 'knex';
import { AppError } from '../../middleware/errorHandler';
import { deleteUploadedFile, deleteUploadedFiles } from '../../services/upload-storage.service';
import { logAudit } from '../../services/audit.service';
import { getUserCountry, applyNonAdminVisibilityRestriction } from '../../services/community-visibility.service';
import * as notificationsService from '../notifications/notifications.service';
import type { CreatePostDtoType, ListPostsQueryDtoType, UpdatePostBodyDtoType } from './posts.dto';
import { escapeLike } from '../../common/like';
import { contentChanged } from '../../common/moderation';
import { assertOwnsUploads } from '../../services/upload-ownership.service';
import { isAdminRole } from '../../common/roles';
import { emitToCommunity, emitToPost, emitToAdmins, emitToCommunityUser } from './community.realtime';

const POST_USER_SELECT = [
  'u.id as user_id', 'u.user_name', 'u.display_name', 'u.avatar', 'u.is_trusted',
];
// Was previously `'c.id as community_id'` — a dead alias that would've
// collided with `p.community_id` (already present via `p.*`), which is why
// every call site below re-wrote these two columns inline instead of using
// this constant. Fixed the alias so it's actually usable, and added the
// community image so post cards (e.g. "Popular posts") can show the real
// community logo instead of only an initials placeholder.
const POST_COMMUNITY_SELECT = [
  'c.id as c_community_id', 'c.name as community_name', 'c.image as community_image',
];

function formatPost(row: Record<string, unknown>, commentCount: number, likeCount: number, isLiked = false, isSaved = false) {
  return {
    id: row['id'],
    content: row['content'],
    images: row['images'],
    video: row['video'] ?? null,
    type: row['type'],
    status: row['status'],
    rejectionReason: row['rejection_reason'] ?? null,
    communityId: row['community_id'],
    userId: row['user_id'],
    createdAt: row['created_at'],
    updatedAt: row['updated_at'],
    user: {
      id: row['user_id'], userName: row['user_name'], displayName: row['display_name'], avatar: row['avatar'],
      // No moderation flags here: this card is served to guests too.
      isTrusted: row['is_trusted'],
    },
    community: { id: row['c_community_id'] ?? row['community_id'], name: row['community_name'], image: row['community_image'] ?? null },
    _count: { comments: commentCount, likes: likeCount },
    isLiked,
    isSaved,
  };
}

async function countComments(postId: string): Promise<number> {
  const [{ total }] = await db('comments').where({ post_id: postId }).count({ total: '*' });
  return Number(total);
}

async function countLikes(postId: string): Promise<number> {
  const [{ total }] = await db('likes').where({ post_id: postId }).count({ total: '*' });
  return Number(total);
}

// Viewer-neutral post card for realtime broadcasts (isLiked/isSaved are always false;
// each client keeps its own per-viewer state).
async function loadPostPayload(postId: string) {
  const row = await db('posts as p')
    .join('users as u', 'p.user_id', 'u.id')
    .join('communities as c', 'p.community_id', 'c.id')
    .where('p.id', postId)
    .select('p.*', ...POST_USER_SELECT, ...POST_COMMUNITY_SELECT)
    .first() as Record<string, unknown> | undefined;
  if (!row) return null;
  return formatPost(row, await countComments(postId), await countLikes(postId));
}

// Realtime fan-out never fails the request that already committed its write.
function realtime(fn: () => void | Promise<void>): void {
  Promise.resolve().then(fn).catch((err) => console.error('[Community] realtime failed:', err));
}

function broadcastStatus(postId: string, authorId: string, status: string): void {
  emitToCommunityUser(authorId, 'post:status', { id: postId, status });
  emitToAdmins('post:status', { id: postId, status });
}

async function notifyAdminsOfPendingPost(postId: string, communityId: string): Promise<void> {
  const admins = await db('users').whereIn('role', ['ADMIN', 'SUPER_ADMIN']).select('id');
  if (!admins.length) return;

  const community = await db('communities').where({ id: communityId }).select('name').first() as Record<string, unknown> | undefined;
  const message = `New post pending approval in ${(community?.['name'] as string) ?? 'a community'}.`;

  await Promise.all(
    (admins as Array<Record<string, unknown>>).map((admin) =>
      notificationsService.create(admin['id'] as string, 'POST_PENDING', message, postId),
    ),
  );
}

// Opt-in ("new post in a joined community") — COMMUNITY_POST defaults to
// muted for everyone (see migration 20240029), so create() silently skips
// every member who hasn't explicitly un-muted it. Safe to call unconditionally.
async function notifyCommunityMembersOfNewPost(postId: string, communityId: string, posterId: string): Promise<void> {
  const community = await db('communities').where({ id: communityId }).select('name').first() as Record<string, unknown> | undefined;
  const members = await db('community_members')
    .where({ community_id: communityId })
    .whereNot({ user_id: posterId })
    .select('user_id');
  if (!members.length) return;

  const message = `New post in ${(community?.['name'] as string) ?? 'your community'}.`;
  await Promise.all(
    (members as Array<Record<string, unknown>>).map((m) =>
      notificationsService.create(m['user_id'] as string, 'COMMUNITY_POST', message, postId),
    ),
  );
}

export async function countPending() {
  const [{ count }] = await db('posts').where({ status: 'PENDING' }).count({ count: '*' });
  return { count: Number(count) };
}

// ---------------------------------------------------------------------------
// Taking part in a community is members-only. A non-member can still read
// everything the community exposes (posts, comments, members), but posting,
// liking and commenting all require having joined first — otherwise the Join
// button is decorative and anyone can write into any community they can see.
// Admins are exempt so the console can still moderate/participate anywhere.
// Undo actions (unlike, unsave, deleting your own content) are deliberately
// NOT gated: someone who left a community must still be able to take back
// what they left behind.
// ---------------------------------------------------------------------------
async function assertCommunityMember(communityId: string, userId: string, action: string): Promise<void> {
  const user = await db('users').where({ id: userId }).select('role').first() as { role?: string } | undefined;
  if (isAdminRole(user?.['role'] as string | undefined)) return;

  // Read-only (official) communities, e.g. Tamilya: members can view only —
  // posting, liking and commenting are admin-only.
  const community = await db('communities').where({ id: communityId }).select('is_readonly').first() as
    { is_readonly: boolean } | undefined;
  if (community?.is_readonly) {
    throw new AppError(403, 'Only admins can post or interact in this community', 'COMMUNITY_READ_ONLY');
  }

  const membership = await db('community_members').where({ community_id: communityId, user_id: userId }).first();
  if (!membership) {
    throw new AppError(403, `Join this community to ${action}`, 'NOT_COMMUNITY_MEMBER');
  }
}

export async function create(data: CreatePostDtoType, userId: string) {
  const user = await db('users').where({ id: userId }).first() as Record<string, unknown> | undefined;
  if (!user) throw new AppError(404, 'User not found', 'USER_FOUND');

  const community = await db('communities').where({ id: data.communityId }).first();
  if (!community) throw new AppError(404, 'Community not found', 'COMMUNITY_FOUND');

  await assertCommunityMember(data.communityId, userId, 'post in it');

  const isAutoApproved = isAdminRole(user['role'] as string | undefined);
  const status = isAutoApproved ? 'APPROVED' : 'PENDING';

  const [post] = await db('posts')
    .insert({
      content: data.content,
      community_id: data.communityId,
      user_id: userId,
      type: data.type ?? 'GENERAL',
      images: data.images ?? [],
      video: data.video ?? null,
      status,
    })
    .returning('*');

  const row = await db('posts as p')
    .join('users as u', 'p.user_id', 'u.id')
    .join('communities as c', 'p.community_id', 'c.id')
    .where('p.id', (post as Record<string, unknown>)['id'] as string)
    .select('p.*', ...POST_USER_SELECT, ...POST_COMMUNITY_SELECT)
    .first() as Record<string, unknown>;

  const newPostId = (post as Record<string, unknown>)['id'] as string;
  if (status === 'PENDING') {
    await notifyAdminsOfPendingPost(newPostId, data.communityId);
  } else {
    await notifyCommunityMembersOfNewPost(newPostId, data.communityId, userId);
  }

  await logAudit(userId, 'POST_CREATED', { communityId: data.communityId, type: data.type ?? 'GENERAL', status }, 'posts', newPostId);

  const created = formatPost(row, 0, 0);
  if (status === 'PENDING') emitToAdmins('post:pending', { post: created });
  else emitToCommunity(data.communityId, 'post:created', { post: created });
  return created;
}

/** Hides content authored by members the viewer has blocked (user_blocks). */
function excludeBlockedAuthors(qb: Knex.QueryBuilder, authorColumn: string, viewerId?: string): void {
  if (!viewerId) return;
  qb.whereNotIn(authorColumn, db('user_blocks').select('blocked_id').where('blocker_id', viewerId));
}

export async function findAll(params: ListPostsQueryDtoType & { isAdmin?: boolean; currentUserId?: string }) {
  const { communityId, type, joined, search, countryId, stateId, cityId, page, limit, isAdmin, currentUserId, userId, hasMedia } = params;
  const offset = (page - 1) * limit;

  const query = db('posts as p')
    .join('users as u', 'p.user_id', 'u.id')
    .join('communities as c', 'p.community_id', 'c.id')
    .select('p.*', ...POST_USER_SELECT, ...POST_COMMUNITY_SELECT);

  // Needs the same communities JOIN as `query` so the visibility restriction
  // below (and any future community-scoped filter) can apply to the count too.
  const countQuery = db('posts as p')
    .join('communities as c', 'p.community_id', 'c.id');

  if (!isAdmin) {
    query.where('p.status', 'APPROVED');
    countQuery.where('p.status', 'APPROVED');
  }
  if (communityId) { query.andWhere('p.community_id', communityId); countQuery.andWhere('p.community_id', communityId); }
  if (type) { query.andWhere('p.type', type); countQuery.andWhere('p.type', type); }

  // Author filter (public profile). Visibility/moderation rules below still apply, and a member
  // who has blocked the viewer shows no posts to them (mirrors the profile's own block check).
  if (userId) {
    query.andWhere('p.user_id', userId);
    countQuery.andWhere('p.user_id', userId);
    if (!isAdmin && currentUserId && currentUserId !== userId) {
      const blockedMe = db('user_blocks').select('blocker_id').where('blocked_id', currentUserId);
      query.whereNotIn('p.user_id', blockedMe);
      countQuery.whereNotIn('p.user_id', blockedMe);
    }
  }
  if (hasMedia === 'true') {
    const media = 'COALESCE(cardinality(p.images), 0) > 0 OR p.video IS NOT NULL';
    query.andWhereRaw(`(${media})`);
    countQuery.andWhereRaw(`(${media})`);
  }

  if (search) {
    query.andWhere(function () {
      this.whereILike('p.content', `%${escapeLike(search)}%`).orWhereILike('c.name', `%${escapeLike(search)}%`);
    });
    countQuery.andWhere(function () {
      this.whereILike('p.content', `%${escapeLike(search)}%`).orWhereILike('c.name', `%${escapeLike(search)}%`);
    });
  }

  // Posts inherit their location from their community — global communities
  // are exempt from the location filter for the same reason
  // communities.service.ts exempts them from its own country/state/city filters.
  if (countryId) {
    query.andWhere(function () { this.where('c.country_id', countryId).orWhere('c.is_global', true); });
    countQuery.andWhere(function () { this.where('c.country_id', countryId).orWhere('c.is_global', true); });
  }
  if (stateId) {
    query.andWhere(function () { this.where('c.state_id', stateId).orWhere('c.is_global', true); });
    countQuery.andWhere(function () { this.where('c.state_id', stateId).orWhere('c.is_global', true); });
  }
  if (cityId) {
    query.andWhere(function () { this.where('c.city_id', cityId).orWhere('c.is_global', true); });
    countQuery.andWhere(function () { this.where('c.city_id', cityId).orWhere('c.is_global', true); });
  }

  // ── Joined filter — restrict to posts from communities the caller is a
  // member of (e.g. the "Joined" tab's Popular posts, which should only
  // surface activity from communities the user actually belongs to).
  if (joined && currentUserId) {
    query.andWhere('p.community_id', 'in', db('community_members').select('community_id').where('user_id', currentUserId));
    countQuery.andWhere('p.community_id', 'in', db('community_members').select('community_id').where('user_id', currentUserId));
  }

  // ── Non-admin visibility restriction — same rule as the community browse
  // list (communities.service.ts): a post only surfaces if its community is
  // global, private-and-matching-the-caller's-own-country, or one they've
  // already joined. Stops e.g. a "Popular posts" widget from leaking posts
  // from a country-private community the user isn't part of.
  if (!isAdmin && currentUserId) {
    const userCountry = await getUserCountry(currentUserId);
    applyNonAdminVisibilityRestriction(query, 'c.', currentUserId, userCountry);
    applyNonAdminVisibilityRestriction(countQuery, 'c.', currentUserId, userCountry);
  } else if (!isAdmin && !currentUserId) {
    // Guest — no account, so no country/membership to scope by; posts are
    // visible only from official Hub / is_global communities, mirroring
    // communities.service.ts's own guest restriction.
    query.where(function () {
      this.where('c.community_type', 'HUB').orWhere('c.is_global', true);
    });
    countQuery.where(function () {
      this.where('c.community_type', 'HUB').orWhere('c.is_global', true);
    });
  }

  // Admin listings are moderation views — a member an admin blocked must stay visible there.
  if (!isAdmin) {
    excludeBlockedAuthors(query, 'p.user_id', currentUserId);
    excludeBlockedAuthors(countQuery, 'p.user_id', currentUserId);
  }

  const [posts, [{ total }]] = await Promise.all([
    query.orderBy('p.created_at', 'desc').limit(limit).offset(offset),
    countQuery.count({ total: '*' }),
  ]);

  const ids = (posts as Array<Record<string, unknown>>).map((p) => p['id'] as string);
  const commentCounts = ids.length ? await db('comments').whereIn('post_id', ids).count({ total: '*' }).select('post_id').groupBy('post_id') : [];
  const likeCounts = ids.length ? await db('likes').whereIn('post_id', ids).count({ total: '*' }).select('post_id').groupBy('post_id') : [];
  const currentUserLikes = (ids.length && currentUserId)
    ? await db('likes').whereIn('post_id', ids).andWhere('user_id', currentUserId).select('post_id')
    : [];
  const currentUserSaves = (ids.length && currentUserId)
    ? await db('post_saves').whereIn('post_id', ids).andWhere('user_id', currentUserId).select('post_id')
    : [];

  const commentMap = new Map((commentCounts as Array<Record<string, unknown>>).map((r) => [r['post_id'], Number(r['total'])]));
  const likeMap = new Map((likeCounts as Array<Record<string, unknown>>).map((r) => [r['post_id'], Number(r['total'])]));
  const likedPostIdSet = new Set((currentUserLikes as Array<Record<string, unknown>>).map((row) => String(row['post_id'])));
  const savedPostIdSet = new Set((currentUserSaves as Array<Record<string, unknown>>).map((row) => String(row['post_id'])));

  const data = (posts as Array<Record<string, unknown>>).map((p) =>
    formatPost(p, commentMap.get(p['id']) ?? 0, likeMap.get(p['id']) ?? 0, likedPostIdSet.has(String(p['id'])), savedPostIdSet.has(String(p['id']))),
  );

  return { data, total: Number(total), page, limit, totalPages: Math.ceil(Number(total) / limit) };
}

export async function findOne(postId: string, currentUserId?: string, isAdmin = false) {
  const row = await db('posts as p')
    .join('users as u', 'p.user_id', 'u.id')
    .join('communities as c', 'p.community_id', 'c.id')
    .where('p.id', postId)
    .select('p.*', ...POST_USER_SELECT, ...POST_COMMUNITY_SELECT)
    .first() as Record<string, unknown> | undefined;
  if (!row) throw new AppError(404, 'Post not found', 'POST_FOUND');

  // Unlike findAll (which every list caller already goes through), this
  // single-row lookup had no moderation/visibility gate at all — anyone
  // with a post's id could fetch a PENDING/REJECTED post, or one from a
  // private community they have no access to. Owners and admins are
  // exempt (matches every other module's findOne pattern); everyone else
  // gets the same 404-shaped denial findAll already applies, so a hidden
  // post's existence doesn't leak via a direct link either.
  const isOwner = !!currentUserId && row['user_id'] === currentUserId;
  if (!isAdmin && !isOwner) {
    if (row['status'] !== 'APPROVED') throw new AppError(404, 'Post not found', 'POST_FOUND');

    const userCountry = currentUserId ? await getUserCountry(currentUserId) : null;
    const visible = await db('posts as p')
      .join('communities as c', 'p.community_id', 'c.id')
      .where('p.id', postId)
      .modify((qb) => {
        if (currentUserId) {
          applyNonAdminVisibilityRestriction(qb, 'c.', currentUserId, userCountry);
        } else {
          qb.where(function () {
            this.where('c.community_type', 'HUB').orWhere('c.is_global', true);
          });
        }
      })
      .first('p.id');
    if (!visible) throw new AppError(404, 'Post not found', 'POST_FOUND');
  }

  const [{ total: commentCount }] = await db('comments').where({ post_id: postId }).count({ total: '*' });
  const [{ total: likeCount }]    = await db('likes').where({ post_id: postId }).count({ total: '*' });
  const isLiked = currentUserId
    ? !!(await db('likes').where({ post_id: postId, user_id: currentUserId }).first())
    : false;
  const isSaved = currentUserId
    ? !!(await db('post_saves').where({ post_id: postId, user_id: currentUserId }).first())
    : false;

  return formatPost(row, Number(commentCount), Number(likeCount), isLiked, isSaved);
}

export async function findPending(page: number, limit: number) {
  return findAll({ page, limit, isAdmin: true, type: undefined, communityId: undefined });
  // Override: only PENDING
}

export interface FindPendingOnlyOptions {
  page:     number;
  limit:    number;
  search?:  string;
  country?: string;
  type?:    'GENERAL' | 'HELP' | 'EMERGENCY' | 'ENQUIRY';
  dateFrom?: string;
  dateTo?:   string;
  sortBy?:  'joined' | 'community' | 'submitter';
  sortDir?: 'asc' | 'desc';
  authorStatus?: 'trusted' | 'untrusted';
}

export async function findPendingOnly(options: FindPendingOnlyOptions) {
  const { page, limit, search, country, type, dateFrom, dateTo, sortBy = 'joined', sortDir = 'desc', authorStatus } = options;
  const offset = (page - 1) * limit;

  const query = db('posts as p')
    .join('users as u', 'p.user_id', 'u.id')
    .join('communities as c', 'p.community_id', 'c.id')
    .where('p.status', 'PENDING')
    .select('p.*', ...POST_USER_SELECT, ...POST_COMMUNITY_SELECT);

  const countQuery = db('posts as p')
    .join('users as u', 'p.user_id', 'u.id')
    .join('communities as c', 'p.community_id', 'c.id')
    .where('p.status', 'PENDING');

  if (authorStatus) {
    query.andWhere('u.is_trusted', authorStatus === 'trusted');
    countQuery.andWhere('u.is_trusted', authorStatus === 'trusted');
  }

  if (search) {
    query.andWhere(function () {
      this.whereILike('c.name', `%${escapeLike(search)}%`).orWhereILike('p.content', `%${escapeLike(search)}%`);
    });
    countQuery.andWhere(function () {
      this.whereILike('c.name', `%${escapeLike(search)}%`).orWhereILike('p.content', `%${escapeLike(search)}%`);
    });
  }
  if (country) {
    query.andWhere('c.country', country);
    countQuery.andWhere('c.country', country);
  }
  if (type) {
    query.andWhere('p.type', type);
    countQuery.andWhere('p.type', type);
  }
  if (dateFrom) {
    query.andWhere('p.created_at', '>=', dateFrom);
    countQuery.andWhere('p.created_at', '>=', dateFrom);
  }
  if (dateTo) {
    const toEnd = `${dateTo}T23:59:59.999Z`;
    query.andWhere('p.created_at', '<=', toEnd);
    countQuery.andWhere('p.created_at', '<=', toEnd);
  }

  const sortColumn = sortBy === 'community' ? 'c.name'
    : sortBy === 'submitter' ? 'u.display_name'
    : 'p.created_at';
  const [posts, [{ total }]] = await Promise.all([
    query.orderBy(sortColumn, sortDir).limit(limit).offset(offset),
    countQuery.count({ total: '*' }),
  ]);

  const ids = (posts as Array<Record<string, unknown>>).map((p) => p['id'] as string);
  const commentCounts = ids.length ? await db('comments').whereIn('post_id', ids).count({ total: '*' }).select('post_id').groupBy('post_id') : [];
  const likeCounts = ids.length ? await db('likes').whereIn('post_id', ids).count({ total: '*' }).select('post_id').groupBy('post_id') : [];

  const commentMap = new Map((commentCounts as Array<Record<string, unknown>>).map((r) => [r['post_id'], Number(r['total'])]));
  const likeMap = new Map((likeCounts as Array<Record<string, unknown>>).map((r) => [r['post_id'], Number(r['total'])]));

  const data = (posts as Array<Record<string, unknown>>).map((p) =>
    formatPost(p, commentMap.get(p['id']) ?? 0, likeMap.get(p['id']) ?? 0),
  );

  return { data, total: Number(total), page, limit, totalPages: Math.ceil(Number(total) / limit) };
}

export async function approve(postId: string, adminId: string) {
  const post = await db('posts').where({ id: postId }).first() as Record<string, unknown> | undefined;
  if (!post) throw new AppError(404, 'Post not found', 'POST_FOUND');

  if (post['status'] === 'APPROVED') {
    const user = await db('users').where({ id: post['user_id'] }).select('id', 'user_name', 'display_name').first();
    return { ...post, user };
  }

  const [updated] = await db('posts').where({ id: postId }).update({ status: 'APPROVED' }).returning('*');
  const updatedRow = updated as Record<string, unknown>;
  const user = await db('users').where({ id: updatedRow['user_id'] }).select('id', 'user_name', 'display_name').first();
  await notificationsService.create(updatedRow['user_id'] as string, 'POST_APPROVED', 'Your post has been approved.', postId, undefined, {});
  await notifyCommunityMembersOfNewPost(postId, updatedRow['community_id'] as string, updatedRow['user_id'] as string);
  await logAudit(adminId, 'POST_APPROVED', { previousStatus: post['status'], author: (user as Record<string, unknown> | undefined)?.['user_name'] }, 'posts', postId);
  realtime(async () => {
    const payload = await loadPostPayload(postId);
    if (payload) emitToCommunity(updatedRow['community_id'] as string, 'post:created', { post: payload });
    broadcastStatus(postId, updatedRow['user_id'] as string, 'APPROVED');
  });
  return { ...updatedRow, user };
}

// Rejecting permanently deletes the submission — there is no lingering
// REJECTED state to resubmit from. Use requestMoreInfo() below when the
// author should be able to fix and resubmit instead.
// Rejecting is terminal but not destructive — the same rule communities
// already follow (see communities.service.reject). The row and its rejection
// reason stay around so the author can still see the post under "My Posts"
// with a Rejected badge and the reason, and edit-and-resubmit it (updatePost
// flips a REJECTED/NEEDS_INFO post back to PENDING). Deleting the row instead
// meant a rejected post — and its images — vanished with nothing but a
// notification, which is why the profile's rejected count was always 0.
// Nothing leaks publicly: every non-admin read path filters to APPROVED.
export async function reject(postId: string, adminId: string, reason?: string) {
  const post = await db('posts').where({ id: postId }).first() as Record<string, unknown> | undefined;
  if (!post) throw new AppError(404, 'Post not found', 'POST_FOUND');

  if (post['status'] === 'REJECTED') {
    const existingUser = await db('users').where({ id: post['user_id'] }).select('id', 'user_name', 'display_name').first();
    return { ...post, user: existingUser };
  }

  const [updated] = await db('posts').where({ id: postId })
    .update({ status: 'REJECTED', rejection_reason: reason ?? null })
    .returning('*');
  const updatedRow = updated as Record<string, unknown>;
  const user = await db('users').where({ id: updatedRow['user_id'] }).select('id', 'user_name', 'display_name').first();

  const message = `Your post has been rejected.${reason ? ` Reason: ${reason}` : ''}`;
  await notificationsService.create(updatedRow['user_id'] as string, 'POST_REJECTED', message, postId);
  await logAudit(adminId, 'POST_REJECTED', { previousStatus: post['status'], reason: reason ?? null, author: (user as Record<string, unknown> | undefined)?.['user_name'] }, 'posts', postId);
  if (post['status'] === 'APPROVED') emitToCommunity(post['community_id'] as string, 'post:removed', { id: postId, communityId: post['community_id'] });
  broadcastStatus(postId, updatedRow['user_id'] as string, 'REJECTED');

  return { ...updatedRow, user };
}

export async function requestMoreInfo(postId: string, adminId: string, reason: string) {
  const post = await db('posts').where({ id: postId }).first() as Record<string, unknown> | undefined;
  if (!post) throw new AppError(404, 'Post not found', 'POST_FOUND');

  const [updated] = await db('posts').where({ id: postId })
    .update({ status: 'NEEDS_INFO', rejection_reason: reason })
    .returning('*');
  const updatedRow = updated as Record<string, unknown>;
  const user = await db('users').where({ id: updatedRow['user_id'] }).select('id', 'user_name', 'display_name').first();
  const message = `More information is needed for your post: ${reason}`;
  await notificationsService.create(updatedRow['user_id'] as string, 'POST_NEEDS_INFO', message, postId);
  await logAudit(adminId, 'POST_NEEDS_INFO', { previousStatus: post['status'], reason, author: (user as Record<string, unknown> | undefined)?.['user_name'] }, 'posts', postId);
  if (post['status'] === 'APPROVED') emitToCommunity(post['community_id'] as string, 'post:removed', { id: postId, communityId: post['community_id'] });
  broadcastStatus(postId, updatedRow['user_id'] as string, 'NEEDS_INFO');
  return { ...updatedRow, user };
}

export async function findMine(userId: string, options: { page: number; limit: number; status?: 'PENDING' | 'APPROVED' | 'REJECTED' | 'NEEDS_INFO'; communityId?: string }) {
  const { page, limit, status, communityId } = options;
  const offset = (page - 1) * limit;

  const query = db('posts as p')
    .join('users as u', 'p.user_id', 'u.id')
    .join('communities as c', 'p.community_id', 'c.id')
    .where('p.user_id', userId)
    .select('p.*', ...POST_USER_SELECT, ...POST_COMMUNITY_SELECT);

  const countQuery = db('posts as p').where('p.user_id', userId);

  if (status) {
    query.andWhere('p.status', status);
    countQuery.andWhere('p.status', status);
  }
  if (communityId) {
    query.andWhere('p.community_id', communityId);
    countQuery.andWhere('p.community_id', communityId);
  }

  const [posts, [{ total }]] = await Promise.all([
    query.orderBy('p.created_at', 'desc').limit(limit).offset(offset),
    countQuery.count({ total: '*' }),
  ]);

  const ids = (posts as Array<Record<string, unknown>>).map((p) => p['id'] as string);
  const commentCounts = ids.length ? await db('comments').whereIn('post_id', ids).count({ total: '*' }).select('post_id').groupBy('post_id') : [];
  const likeCounts = ids.length ? await db('likes').whereIn('post_id', ids).count({ total: '*' }).select('post_id').groupBy('post_id') : [];

  const commentMap = new Map((commentCounts as Array<Record<string, unknown>>).map((r) => [r['post_id'], Number(r['total'])]));
  const likeMap = new Map((likeCounts as Array<Record<string, unknown>>).map((r) => [r['post_id'], Number(r['total'])]));

  const data = (posts as Array<Record<string, unknown>>).map((p) =>
    formatPost(p, commentMap.get(p['id']) ?? 0, likeMap.get(p['id']) ?? 0),
  );

  return { data, total: Number(total), page, limit, totalPages: Math.ceil(Number(total) / limit) };
}

export async function deletePost(postId: string, userId: string) {
  const post = await db('posts').where({ id: postId }).first() as Record<string, unknown> | undefined;
  if (!post) throw new AppError(404, 'Post not found', 'POST_FOUND');

  if (post['user_id'] !== userId) {
    const user = await db('users').where({ id: userId }).first() as Record<string, unknown> | undefined;
    if (!user || !isAdminRole(user['role'] as string | undefined)) throw new AppError(403, 'You can only delete your own posts', 'ONLY_DELETE_OWN_POSTS');
  }

  await db('posts').where({ id: postId }).delete();
  deleteUploadedFiles(post['images']);
  deleteUploadedFile(post['video']);

  if (post['status'] === 'APPROVED') {
    emitToCommunity(post['community_id'] as string, 'post:removed', { id: postId, communityId: post['community_id'] });
  } else {
    broadcastStatus(postId, post['user_id'] as string, 'DELETED');
  }
  const byAdmin = post['user_id'] !== userId;
  await logAudit(userId, 'POST_DELETED', { byAdmin, communityId: post['community_id'] }, 'posts', postId);
  if (byAdmin) {
    await notificationsService.create(post['user_id'] as string, 'POST_REMOVED', 'Your post was removed by an administrator.', undefined, undefined, {});
  }

  return { message: 'Post deleted successfully' };
}

export async function updatePost(postId: string, userId: string, data: UpdatePostBodyDtoType) {
  const post = await db('posts').where({ id: postId }).first() as Record<string, unknown> | undefined;
  if (!post) throw new AppError(404, 'Post not found', 'POST_FOUND');

  const isOwner = post['user_id'] === userId;
  const editor = await db('users').where({ id: userId }).first() as Record<string, unknown> | undefined;
  if (!isOwner && (!editor || !isAdminRole(editor['role'] as string | undefined))) {
    throw new AppError(403, 'You can only edit your own posts', 'ONLY_EDIT_OWN_POSTS');
  }

  await assertOwnsUploads(userId, !isOwner, [...(data.images ?? []), data.video], [...((post['images'] as unknown[]) ?? []), post['video']]);

  const updateFields: Record<string, unknown> = {};
  if (data.content  !== undefined) updateFields['content'] = data.content;
  if (data.type     !== undefined) updateFields['type']    = data.type;
  if (data.images   !== undefined) updateFields['images']  = data.images;
  if (data.video    !== undefined) updateFields['video']   = data.video;

  // Resubmitting a rejected or needs-info post: the author editing their own
  // post re-enters the approval gate exactly like a brand-new post, instead
  // of silently staying REJECTED/NEEDS_INFO after the edit.
  if (isOwner && editor && (post['status'] === 'REJECTED' || post['status'] === 'NEEDS_INFO')) {
    const isAutoApproved = isAdminRole(editor['role'] as string | undefined);
    updateFields['status'] = isAutoApproved ? 'APPROVED' : 'PENDING';
    updateFields['rejection_reason'] = null;
  } else if (
    isOwner && editor && !isAdminRole(editor['role'] as string | undefined) && post['status'] === 'APPROVED'
    && contentChanged(data as Record<string, unknown>, post, { content: 'content', type: 'type', images: 'images', video: 'video' })
  ) {
    // Editing live content sends it back through moderation, otherwise approval is a one-time bypass.
    updateFields['status'] = 'PENDING';
    updateFields['rejection_reason'] = null;
  }

  if (Object.keys(updateFields).length === 0) throw new AppError(400, 'No fields to update', 'FIELDS_UPDATE');

  await db('posts').where({ id: postId }).update(updateFields);

  if (data.images !== undefined) {
    const oldImages = Array.isArray(post['images']) ? (post['images'] as unknown[]) : [];
    const newImages = data.images ?? [];
    deleteUploadedFiles(oldImages.filter((img) => typeof img === 'string' && !newImages.includes(img)));
  }

  // Same rule for the video: drop the old file once it is no longer the
  // one referenced by the row, whether it was replaced or cleared.
  if (data.video !== undefined && post['video'] && post['video'] !== data.video) {
    deleteUploadedFile(post['video']);
  }

  if (updateFields['status'] === 'PENDING') {
    await notifyAdminsOfPendingPost(postId, post['community_id'] as string);
  }

  await logAudit(userId, 'POST_UPDATED', { byAdmin: !isOwner, fields: Object.keys(updateFields) }, 'posts', postId);

  const row = await db('posts as p')
    .join('users as u', 'p.user_id', 'u.id')
    .join('communities as c', 'p.community_id', 'c.id')
    .where('p.id', postId)
    .select('p.*', ...POST_USER_SELECT, ...POST_COMMUNITY_SELECT)
    .first() as Record<string, unknown>;

  const [{ total: commentCount }] = await db('comments').where({ post_id: postId }).count({ total: '*' });
  const [{ total: likeCount }]    = await db('likes').where({ post_id: postId }).count({ total: '*' });

  const updated = formatPost(row, Number(commentCount), Number(likeCount));
  const finalStatus = (updateFields['status'] as string | undefined) ?? (post['status'] as string);
  const communityId = post['community_id'] as string;
  if (finalStatus === 'APPROVED') {
    emitToCommunity(communityId, 'post:updated', { post: updated });
  } else if (post['status'] === 'APPROVED') {
    emitToCommunity(communityId, 'post:removed', { id: postId, communityId });
  }
  if (finalStatus === 'PENDING') emitToAdmins('post:pending', { post: updated });
  if (finalStatus !== post['status']) broadcastStatus(postId, post['user_id'] as string, finalStatus);

  return updated;
}

export async function like(postId: string, userId: string) {
  const post = await db('posts').where({ id: postId }).first() as Record<string, unknown> | undefined;
  if (!post) throw new AppError(404, 'Post not found', 'POST_FOUND');

  if (post['status'] !== 'APPROVED' && post['user_id'] !== userId) throw new AppError(404, 'Post not found', 'POST_FOUND');
  await assertCommunityMember(post['community_id'] as string, userId, 'like posts in it');

  const existing = await db('likes').where({ post_id: postId, user_id: userId }).first();
  if (existing) throw new AppError(409, 'You have already liked this post', 'HAVE_ALREADY_LIKED_POST');

  // A concurrent duplicate request loses the unique-constraint race: report it as
  // "already liked" instead of a 500.
  try {
    await db('likes').insert({ post_id: postId, user_id: userId });
  } catch (err) {
    if ((err as { code?: string }).code === '23505') {
      throw new AppError(409, 'You have already liked this post', 'HAVE_ALREADY_LIKED_POST');
    }
    throw err;
  }
  const [{ total: likeCount }] = await db('likes').where({ post_id: postId }).count({ total: '*' });
  if (post['status'] === 'APPROVED') {
    emitToCommunity(post['community_id'] as string, 'post:likes', { postId, likeCount: Number(likeCount), actorId: userId });
  }

  const ownerId = post['user_id'] as string;
  if (ownerId !== userId) {
    const actor = await db('users').where({ id: userId }).select('display_name', 'user_name').first() as
      { display_name: string; user_name: string } | undefined;
    const actorName = actor?.display_name || actor?.user_name || 'Someone';
    await notificationsService.create(
      ownerId, 'NEW_LIKE', `${actorName} liked your post`, postId,
      { actorName, aggregateLabel: 'liked your post' },
    );
  }

  return { message: 'Post liked successfully', likeCount: Number(likeCount) };
}

export async function unlike(postId: string, userId: string) {
  const likeRow = await db('likes').where({ post_id: postId, user_id: userId }).first() as Record<string, unknown> | undefined;
  if (!likeRow) throw new AppError(404, 'You have not liked this post', 'HAVE_LIKED_POST');

  await db('likes').where({ id: likeRow['id'] }).delete();
  const [{ total: likeCount }] = await db('likes').where({ post_id: postId }).count({ total: '*' });
  realtime(async () => {
    const post = await db('posts').where({ id: postId }).select('status', 'community_id').first() as
      { status: string; community_id: string } | undefined;
    if (post?.status === 'APPROVED') {
      emitToCommunity(post.community_id, 'post:likes', { postId, likeCount: Number(likeCount), actorId: userId });
    }
  });
  return { message: 'Post unliked successfully', likeCount: Number(likeCount) };
}

export async function savePost(postId: string, userId: string, isAdmin = false) {
  // findOne applies the moderation/visibility gate (404 for hidden posts).
  await findOne(postId, userId, isAdmin);

  const existing = await db('post_saves').where({ post_id: postId, user_id: userId }).first();
  if (existing) throw new AppError(409, 'You have already saved this post', 'HAVE_ALREADY_SAVED_POST');

  await db('post_saves').insert({ post_id: postId, user_id: userId });
  return { message: 'Post saved successfully' };
}

export async function unsavePost(postId: string, userId: string) {
  const saveRow = await db('post_saves').where({ post_id: postId, user_id: userId }).first() as Record<string, unknown> | undefined;
  if (!saveRow) throw new AppError(404, 'You have not saved this post', 'HAVE_SAVED_POST');

  await db('post_saves').where({ id: saveRow['id'] }).delete();
  return { message: 'Post unsaved successfully' };
}

// Ordered by save time (most recently saved first) rather than post creation
// time — that's the meaningful "recent" for a saved-items list. isSaved is
// hardcoded true since every row here is, by definition, saved by userId.
export async function findSaved(userId: string, options: { page: number; limit: number }) {
  const { page, limit } = options;
  const offset = (page - 1) * limit;

  const query = db('posts as p')
    .join('users as u', 'p.user_id', 'u.id')
    .join('communities as c', 'p.community_id', 'c.id')
    .join('post_saves as ps', 'ps.post_id', 'p.id')
    .where('ps.user_id', userId)
    .andWhere('p.status', 'APPROVED')
    .select('p.*', 'ps.created_at as saved_at', ...POST_USER_SELECT, ...POST_COMMUNITY_SELECT);

  const countQuery = db('post_saves as ps')
    .join('posts as p', 'p.id', 'ps.post_id')
    .where('ps.user_id', userId)
    .andWhere('p.status', 'APPROVED');

  const [posts, [{ total }]] = await Promise.all([
    query.orderBy('ps.created_at', 'desc').limit(limit).offset(offset),
    countQuery.count({ total: '*' }),
  ]);

  const ids = (posts as Array<Record<string, unknown>>).map((p) => p['id'] as string);
  const commentCounts = ids.length ? await db('comments').whereIn('post_id', ids).count({ total: '*' }).select('post_id').groupBy('post_id') : [];
  const likeCounts = ids.length ? await db('likes').whereIn('post_id', ids).count({ total: '*' }).select('post_id').groupBy('post_id') : [];
  const currentUserLikes = ids.length
    ? await db('likes').whereIn('post_id', ids).andWhere('user_id', userId).select('post_id')
    : [];

  const commentMap = new Map((commentCounts as Array<Record<string, unknown>>).map((r) => [r['post_id'], Number(r['total'])]));
  const likeMap = new Map((likeCounts as Array<Record<string, unknown>>).map((r) => [r['post_id'], Number(r['total'])]));
  const likedPostIdSet = new Set((currentUserLikes as Array<Record<string, unknown>>).map((row) => String(row['post_id'])));

  const data = (posts as Array<Record<string, unknown>>).map((p) =>
    formatPost(p, commentMap.get(p['id']) ?? 0, likeMap.get(p['id']) ?? 0, likedPostIdSet.has(String(p['id'])), true),
  );

  return { data, total: Number(total), page, limit, totalPages: Math.ceil(Number(total) / limit) };
}


export async function getComments(postId: string, page: number, limit: number, viewer?: { id?: string; isAdmin: boolean }) {
  // Comments inherit the post's visibility: a pending/rejected post or one in a
  // community the viewer cannot see exposes nothing.
  await findOne(postId, viewer?.id, viewer?.isAdmin ?? false);

  const currentUserId = viewer?.id;
  const offset = (page - 1) * limit;

  const listQuery = db('comments as cm')
    .join('users as u', 'cm.user_id', 'u.id')
    .where('cm.post_id', postId)
    .select('cm.*', 'u.id as uid', 'u.user_name', 'u.display_name', 'u.avatar');
  const countQuery = db('comments as cm').where('cm.post_id', postId);
  excludeBlockedAuthors(listQuery, 'cm.user_id', currentUserId);
  excludeBlockedAuthors(countQuery, 'cm.user_id', currentUserId);

  const [comments, [{ total }]] = await Promise.all([
    listQuery.orderBy('cm.created_at', 'desc').limit(limit).offset(offset),
    countQuery.count({ total: '*' }),
  ]);

  const data = (comments as Array<Record<string, unknown>>).map((c) => ({
    id: c['id'],
    content: c['content'],
    postId: c['post_id'],
    createdAt: c['created_at'],
    updatedAt: c['updated_at'],
    user: { id: c['uid'], userName: c['user_name'], displayName: c['display_name'], avatar: c['avatar'] },
  }));

  return { data, total: Number(total), page, limit, totalPages: Math.ceil(Number(total) / limit) };
}

export async function addComment(postId: string, userId: string, content: string) {
  const post = await db('posts').where({ id: postId }).first() as Record<string, unknown> | undefined;
  if (!post) throw new AppError(404, 'Post not found', 'POST_FOUND');

  if (post['status'] !== 'APPROVED' && post['user_id'] !== userId) throw new AppError(404, 'Post not found', 'POST_FOUND');
  await assertCommunityMember(post['community_id'] as string, userId, 'comment in it');

  const [comment] = await db('comments')
    .insert({ content, post_id: postId, user_id: userId })
    .returning('*');

  const user = await db('users').where({ id: userId }).select('id', 'user_name', 'display_name', 'avatar').first() as Record<string, unknown> | undefined;
  const commentRow = comment as Record<string, unknown>;

  const ownerId = post['user_id'] as string;
  if (ownerId !== userId) {
    const actorName = (user?.['display_name'] as string) || (user?.['user_name'] as string) || 'Someone';
    await notificationsService.create(
      ownerId, 'NEW_COMMENT', `${actorName} commented on your post`, postId,
      { actorName, aggregateLabel: 'commented on your post' },
    );
  }

  const result = {
    id: commentRow['id'],
    content: commentRow['content'],
    postId: commentRow['post_id'],
    userId: commentRow['user_id'],
    createdAt: commentRow['created_at'],
    updatedAt: commentRow['updated_at'],
    user: user
      ? {
          id: user['id'],
          userName: user['user_name'],
          displayName: user['display_name'],
          avatar: user['avatar'],
        }
      : undefined,
  };

  realtime(async () => {
    const commentCount = await countComments(postId);
    emitToPost(postId, 'comment:created', { comment: result, commentCount, actorId: userId });
    if (post['status'] === 'APPROVED') {
      emitToCommunity(post['community_id'] as string, 'post:comments', { postId, commentCount, actorId: userId });
    }
  });
  return result;
}

export async function deleteComment(commentId: string, userId: string) {
  const comment = await db('comments').where({ id: commentId }).first() as Record<string, unknown> | undefined;
  if (!comment) throw new AppError(404, 'Comment not found', 'COMMENT_FOUND');

  if (comment['user_id'] !== userId) {
    const user = await db('users').where({ id: userId }).first() as Record<string, unknown> | undefined;
    if (!user || !isAdminRole(user['role'] as string | undefined)) throw new AppError(403, 'You can only delete your own comments', 'ONLY_DELETE_OWN_COMMENTS');
  }

  await db('comments').where({ id: commentId }).delete();

  const postId = comment['post_id'] as string;
  realtime(async () => {
    const post = await db('posts').where({ id: postId }).select('status', 'community_id').first() as
      { status: string; community_id: string } | undefined;
    const commentCount = await countComments(postId);
    emitToPost(postId, 'comment:deleted', { commentId, postId, commentCount });
    if (post?.status === 'APPROVED') emitToCommunity(post.community_id, 'post:comments', { postId, commentCount });
  });
  return { message: 'Comment deleted successfully' };
}
