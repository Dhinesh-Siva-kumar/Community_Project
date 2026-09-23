import type { Knex } from 'knex';
import { promises as fs } from 'fs';
import * as path from 'path';
import { v4 as uuidv4 } from 'uuid';
import db from '../../config/db';
import { env } from '../../config/env';
import { AppError } from '../../middleware/errorHandler';
import { logAudit } from '../../services/audit.service';
import * as notificationsService from '../notifications/notifications.service';
import { UPLOADS_BASE } from '../../services/upload-storage.service';
import { FileValidationService } from '../../services/file-validation.service';
import type {
  RegisterStudentProfileDtoType,
  UpdateStudentProfileDtoType,
  SearchStudentsQueryDtoType,
  CreateConnectionRequestDtoType,
  CreateStudentReportDtoType,
  ListChatMessagesQueryDtoType,
  VerificationQueueQueryDtoType,
  AdminListStudentsQueryDtoType,
  AdminListReportsQueryDtoType,
  AdminResolveReportDtoType,
} from './student-connect.dto';

// ============================================================
// Dual-model toggle (STUDENT_CONNECT_SPEC.md §2) — every branch point in
// this file funnels through these two helpers, nothing else reads
// env.STUDENT_CONNECT_MODEL directly.
// ============================================================
export function isChatModel(): boolean {
  return env.STUDENT_CONNECT_MODEL === 'IN_APP_CHAT';
}

export function getConfig() {
  return {
    model: env.STUDENT_CONNECT_MODEL,
    chatEnabled: isChatModel(),
    paidMentoringSelectable: isChatModel(),
  };
}

/**
 * Public, aggregate-only social proof for the Student Connect landing
 * (guests and not-yet-registered members). Counts only — never names,
 * photos or any per-student data, so it's safe without authentication.
 */
export async function getShowcase() {
  const active = () => db('student_profiles').where('is_active', true);
  const [students, verified, mentors, countries, universities] = await Promise.all([
    active().count({ total: '*' }).first(),
    active().where('verification_status', 'verified').count({ total: '*' }).first(),
    active().where('mentor_available', true).count({ total: '*' }).first(),
    active().countDistinct({ total: 'country_id' }).first(),
    active().whereNotNull('university_id').countDistinct({ total: 'university_id' }).first(),
  ]) as Array<{ total: string | number } | undefined>;
  const n = (r: { total: string | number } | undefined) => Number(r?.total ?? 0);
  return {
    students: n(students), verified: n(verified), mentors: n(mentors),
    countries: n(countries), universities: n(universities),
  };
}

/** Chat endpoints behave as if they don't exist under Contact Sharing — a
 * 404, not a 403, so disabling the model never leaks that chat exists. */
function assertChatModelEnabled(): void {
  if (!isChatModel()) throw new AppError(404, 'Not found', 'NOT_FOUND');
}

// ============================================================
// Mappers
// ============================================================
function mapProfileRow(row: Record<string, unknown>) {
  return {
    id: row['id'],
    userId: row['user_id'],
    firstName: row['first_name'],
    photoUrl: row['photo_url'],
    countryId: row['country_id'],
    regionId: row['region_id'],
    cityId: row['city_id'],
    cityFreeText: row['city_free_text'],
    universityId: row['university_id'],
    universityFreeText: row['university_free_text'],
    course: row['course'],
    studyLevel: row['study_level'],
    yearOfStudy: row['year_of_study'],
    languages: row['languages'] ?? [],
    shortIntro: row['short_intro'],
    previousCountryId: row['previous_country_id'],
    academicBackground: row['academic_background'],
    areasOfHelp: row['areas_of_help'] ?? [],
    mentorAvailable: row['mentor_available'],
    mentoringType: row['mentoring_type'],
    consultationPrice: row['consultation_price'],
    verificationStatus: row['verification_status'],
    verificationMethod: row['verification_method'],
    lastRejectionReason: row['last_rejection_reason'],
    isActive: row['is_active'],
    createdAt: row['created_at'],
    updatedAt: row['updated_at'],
    // Joined names — present only when the query joined master_states/cities.
    regionName: row['region_name'] ?? null,
    cityName: row['city_name'] ?? null,
  };
}

/** What OTHER students may see: drops the admin's private verification
 * notes (reason / method). The verification document is never mapped by
 * mapProfileRow in the first place. */
function mapPublicProfileRow(row: Record<string, unknown>) {
  const { lastRejectionReason: _reason, verificationMethod: _method, ...rest } = mapProfileRow(row);
  return rest;
}

/** The owner's own view — adds the attached verification document's
 * metadata (never its storage path) and the joined display names. */
function mapOwnProfileRow(row: Record<string, unknown>) {
  return {
    ...mapProfileRow(row),
    universityName: row['university_name'] ?? row['university_free_text'] ?? null,
    countryName: row['country_name'] ?? null,
    previousCountryName: row['previous_country_name'] ?? null,
    verificationDocument: documentMeta(row),
  };
}

/** Attached verification document's display metadata — never the file path. */
function documentMeta(row: Record<string, unknown>) {
  return row['verification_document']
    ? { name: row['verification_document_name'], mimeType: row['verification_document_mime'] }
    : null;
}

/** A profile row with every display name the owner / admin views need. */
function profileWithNamesQuery() {
  return db('student_profiles as sp')
    .leftJoin('master_universities as univ', 'sp.university_id', 'univ.id')
    .leftJoin('master_countries as c', 'sp.country_id', 'c.id')
    .leftJoin('master_countries as prev', 'sp.previous_country_id', 'prev.id')
    .leftJoin('master_states as st', 'sp.region_id', 'st.id')
    .leftJoin('master_cities as ct', 'sp.city_id', 'ct.id')
    .select(
      'sp.*', 'univ.name as university_name', 'c.name as country_name', 'prev.name as previous_country_name',
      'st.name as region_name', 'ct.name as city_name',
    );
}

function mapConnectionRequestRow(row: Record<string, unknown>) {
  return {
    id: row['id'],
    fromUserId: row['from_user_id'],
    toUserId: row['to_user_id'],
    message: row['message'],
    status: row['status'],
    createdAt: row['created_at'],
    respondedAt: row['responded_at'],
  };
}

function mapConnectionRow(row: Record<string, unknown>) {
  return {
    id: row['id'],
    userAId: row['user_a_id'],
    userBId: row['user_b_id'],
    connectedAt: row['connected_at'],
  };
}

function mapChatMessageRow(row: Record<string, unknown>) {
  return {
    id: row['id'],
    threadId: row['thread_id'],
    senderUserId: row['sender_user_id'],
    text: row['body'],
    createdAt: row['created_at'],
    readAt: row['read_at'],
  };
}

async function areConnected(userA: string, userB: string): Promise<boolean> {
  const [a, b] = [userA, userB].sort();
  const row = await db('student_connections').where({ user_a_id: a, user_b_id: b }).first();
  return !!row;
}

// ============================================================
// Profile CRUD — a missing row IS the "unregistered" state
// (STUDENT_CONNECT_SPEC.md §4); there is no separate status value for it.
// ============================================================
export async function getMyProfile(userId: string) {
  const row = await profileWithNamesQuery().where('sp.user_id', userId).first();
  if (!row) throw new AppError(404, 'Student profile not found', 'STUDENT_PROFILE_NOT_FOUND');
  return mapOwnProfileRow(row as Record<string, unknown>);
}

export async function registerProfile(userId: string, dto: RegisterStudentProfileDtoType) {
  const existing = await db('student_profiles').where({ user_id: userId }).first();
  if (existing) throw new AppError(409, 'Student profile already exists', 'STUDENT_PROFILE_ALREADY_EXISTS');

  const document = dto.verificationDocument ? await resolveVerificationDocument(userId, dto.verificationDocument) : null;

  const [row] = await db('student_profiles')
    .insert({
      user_id: userId,
      first_name: dto.firstName,
      photo_url: dto.photoUrl ?? null,
      country_id: dto.countryId,
      region_id: dto.regionId ?? null,
      city_id: dto.cityId ?? null,
      city_free_text: dto.cityFreeText ?? null,
      university_id: dto.universityId ?? null,
      university_free_text: dto.universityFreeText ?? null,
      course: dto.course,
      study_level: dto.studyLevel,
      year_of_study: dto.yearOfStudy,
      languages: dto.languages,
      short_intro: dto.shortIntro,
      previous_country_id: dto.previousCountryId ?? null,
      academic_background: dto.academicBackground ?? null,
      areas_of_help: dto.areasOfHelp ?? [],
      verification_status: 'pending',
      verification_method: document ? 'student_id' : 'manual_admin',
      verification_document: document?.file ?? null,
      verification_document_name: document?.name ?? null,
      verification_document_mime: document?.mimeType ?? null,
    })
    .returning('*');

  await logAudit(
    userId, 'STUDENT_PROFILE_REGISTERED',
    { course: dto.course, countryId: dto.countryId, withDocument: !!document },
    'student_profiles', row['id'] as string,
  );
  return getMyProfile(userId);
}

export async function updateMyProfile(userId: string, dto: UpdateStudentProfileDtoType) {
  const existing = await db('student_profiles').where({ user_id: userId }).first() as Record<string, unknown> | undefined;
  if (!existing) throw new AppError(404, 'Student profile not found', 'STUDENT_PROFILE_NOT_FOUND');

  const updates: Record<string, unknown> = {};
  if (dto.firstName !== undefined) updates['first_name'] = dto.firstName;
  if (dto.photoUrl !== undefined) updates['photo_url'] = dto.photoUrl;
  if (dto.countryId !== undefined) updates['country_id'] = dto.countryId;
  if (dto.regionId !== undefined) updates['region_id'] = dto.regionId;
  if (dto.cityId !== undefined) updates['city_id'] = dto.cityId;
  if (dto.cityFreeText !== undefined) updates['city_free_text'] = dto.cityFreeText;
  if (dto.universityId !== undefined) updates['university_id'] = dto.universityId;
  if (dto.universityFreeText !== undefined) updates['university_free_text'] = dto.universityFreeText;
  if (dto.course !== undefined) updates['course'] = dto.course;
  if (dto.studyLevel !== undefined) updates['study_level'] = dto.studyLevel;
  if (dto.yearOfStudy !== undefined) updates['year_of_study'] = dto.yearOfStudy;
  if (dto.languages !== undefined) updates['languages'] = dto.languages;
  if (dto.shortIntro !== undefined) updates['short_intro'] = dto.shortIntro;
  if (dto.previousCountryId !== undefined) updates['previous_country_id'] = dto.previousCountryId;
  if (dto.academicBackground !== undefined) updates['academic_background'] = dto.academicBackground;
  if (dto.areasOfHelp !== undefined) updates['areas_of_help'] = dto.areasOfHelp;
  if (dto.mentorAvailable !== undefined) updates['mentor_available'] = dto.mentorAvailable;

  if (dto.verificationDocument !== undefined && dto.verificationDocument !== existing['verification_document']) {
    const document = dto.verificationDocument
      ? await resolveVerificationDocument(userId, dto.verificationDocument)
      : null;
    updates['verification_document'] = document?.file ?? null;
    updates['verification_document_name'] = document?.name ?? null;
    updates['verification_document_mime'] = document?.mimeType ?? null;
    if (existing['verification_status'] !== 'verified') {
      updates['verification_method'] = document ? 'student_id' : 'manual_admin';
    }
  }

  // Branch point 3 (plan §1): paid mentoring types are rejected outright
  // under Contact Sharing — not just disabled client-side.
  if (dto.mentoringType !== undefined) {
    if (dto.mentoringType !== 'free_chat' && !isChatModel()) {
      throw new AppError(400, 'Paid mentoring is not available', 'STUDENT_CONNECT_PAID_MENTORING_DISABLED');
    }
    updates['mentoring_type'] = dto.mentoringType;
  }

  if (Object.keys(updates).length === 0) return getMyProfile(userId);

  // A pending profile an admin asked more info about is read-only in the
  // admin queue until the student edits it — editing profile content IS the
  // resubmission, so clearing the reason puts it back in the actionable
  // queue. Mentoring toggles alone don't count.
  const MENTORING_ONLY = new Set(['mentor_available', 'mentoring_type', 'areas_of_help']);
  const editsProfileContent = Object.keys(updates).some((k) => !MENTORING_ONLY.has(k));
  if (existing['verification_status'] === 'pending' && existing['last_rejection_reason'] && editsProfileContent) {
    updates['last_rejection_reason'] = null;
  }

  const [row] = await db('student_profiles').where({ user_id: userId }).update(updates).returning('*');
  await logAudit(userId, 'STUDENT_PROFILE_UPDATED', { fields: Object.keys(updates) }, 'student_profiles', row['id'] as string);
  return getMyProfile(userId);
}

// ============================================================
// Discover search — query contract matches STUDENT_CONNECT_SPEC.md §8.5
// ============================================================
export async function searchStudents(viewerId: string, query: SearchStudentsQueryDtoType) {
  const { q, countryId, studyLevel, language, verifiedOnly, mentorOnly, freeOnly, page, limit } = query;
  const offset = (page - 1) * limit;

  function applyFilters(qb: Knex.QueryBuilder): void {
    qb.where('sp.is_active', true).whereNot('sp.user_id', viewerId);
    qb.whereNotExists(function (this: Knex.QueryBuilder) {
      this.select(1).from('student_blocks as b').whereRaw(
        '(b.blocker_user_id = ? AND b.blocked_user_id = sp.user_id) OR (b.blocker_user_id = sp.user_id AND b.blocked_user_id = ?)',
        [viewerId, viewerId],
      );
    });
    if (countryId) qb.where('sp.country_id', countryId);
    if (studyLevel) qb.where('sp.study_level', studyLevel);
    if (language) qb.whereRaw('? = ANY(sp.languages)', [language]);
    if (verifiedOnly) qb.where('sp.verification_status', 'verified');
    if (mentorOnly) qb.where('sp.mentor_available', true);
    if (freeOnly) qb.where('sp.mentor_available', true).where('sp.mentoring_type', 'free_chat');
    if (q) {
      qb.where((b) => {
        b.whereILike('sp.first_name', `%${q}%`)
          .orWhereILike('sp.course', `%${q}%`)
          .orWhereILike('univ.name', `%${q}%`);
      });
    }
  }

  const baseQuery = () => db('student_profiles as sp')
    .leftJoin('master_universities as univ', 'sp.university_id', 'univ.id')
    .leftJoin('master_countries as c', 'sp.country_id', 'c.id');

  const dataQuery = baseQuery()
    .leftJoin('master_cities as ct', 'sp.city_id', 'ct.id')
    .select('sp.*', 'univ.name as university_name', 'c.name as country_name', 'ct.name as city_name')
    .orderBy('sp.created_at', 'desc')
    .limit(limit)
    .offset(offset);
  const countQuery = baseQuery().count({ total: '*' });
  applyFilters(dataQuery);
  applyFilters(countQuery);

  const [rows, countRows] = await Promise.all([dataQuery, countQuery]);
  const total = Number((countRows[0] as { total: string | number })?.total ?? 0);

  const userIds = (rows as Array<Record<string, unknown>>).map((r) => r['user_id'] as string);
  const [connectionRows, savedRows] = userIds.length
    ? await Promise.all([
      db('student_connections')
        .where((b) => b.where('user_a_id', viewerId).orWhere('user_b_id', viewerId))
        .andWhere((b) => b.whereIn('user_a_id', userIds).orWhereIn('user_b_id', userIds)),
      db('student_saved_profiles').where({ user_id: viewerId }).whereIn('saved_user_id', userIds),
    ])
    : [[], []];

  const connectedUserIds = new Set<string>();
  (connectionRows as Array<Record<string, unknown>>).forEach((c) => {
    const other = c['user_a_id'] === viewerId ? c['user_b_id'] : c['user_a_id'];
    connectedUserIds.add(other as string);
  });
  const savedUserIds = new Set((savedRows as Array<Record<string, unknown>>).map((s) => s['saved_user_id'] as string));

  const data = (rows as Array<Record<string, unknown>>).map((r) => ({
    ...mapPublicProfileRow(r),
    universityName: r['university_name'] ?? r['university_free_text'],
    countryName: r['country_name'],
    isConnected: connectedUserIds.has(r['user_id'] as string),
    isSaved: savedUserIds.has(r['user_id'] as string),
  }));

  return { data, total, page, limit, totalPages: Math.ceil(total / limit) };
}

// ============================================================
// Public profile view — the privacy mechanism itself (plan §1 branch 2).
// ============================================================
export async function getPublicProfile(viewerId: string, targetUserId: string) {
  const row = await db('student_profiles as sp')
    .leftJoin('master_universities as univ', 'sp.university_id', 'univ.id')
    .leftJoin('master_countries as c', 'sp.country_id', 'c.id')
    .leftJoin('master_cities as ct', 'sp.city_id', 'ct.id')
    .where('sp.user_id', targetUserId)
    .select('sp.*', 'univ.name as university_name', 'c.name as country_name', 'ct.name as city_name')
    .first() as Record<string, unknown> | undefined;
  if (!row) throw new AppError(404, 'Student profile not found', 'STUDENT_PROFILE_NOT_FOUND');

  const connected = await areConnected(viewerId, targetUserId);
  const isSavedRow = await db('student_saved_profiles').where({ user_id: viewerId, saved_user_id: targetUserId }).first();

  const shaped: Record<string, unknown> = {
    ...mapPublicProfileRow(row),
    universityName: row['university_name'] ?? row['university_free_text'],
    countryName: row['country_name'],
    isConnected: connected,
    isSaved: !!isSavedRow,
  };

  if (isChatModel()) {
    // Never returned under this model, connected or not.
    shaped['chatUnlocked'] = connected;
  } else if (connected) {
    const user = await db('users').where({ id: targetUserId }).select('email', 'phone_no').first() as
      { email: string | null; phone_no: string | null } | undefined;
    shaped['email'] = user?.email ?? null;
    shaped['phone'] = user?.phone_no ?? null;
  }

  return shaped;
}

// ============================================================
// Connection request lifecycle
// ============================================================
export async function createConnectionRequest(fromUserId: string, dto: CreateConnectionRequestDtoType) {
  if (dto.toUserId === fromUserId) {
    throw new AppError(400, 'Cannot send a connection request to yourself', 'STUDENT_CONNECT_SELF_REQUEST');
  }

  const blocked = await db('student_blocks')
    .where((b) => b.where({ blocker_user_id: fromUserId, blocked_user_id: dto.toUserId })
      .orWhere({ blocker_user_id: dto.toUserId, blocked_user_id: fromUserId }))
    .first();
  if (blocked) throw new AppError(403, 'Cannot send a request to this user', 'STUDENT_CONNECT_BLOCKED');

  if (await areConnected(fromUserId, dto.toUserId)) {
    throw new AppError(409, 'Already connected', 'STUDENT_CONNECT_ALREADY_CONNECTED');
  }

  const existingPending = await db('student_connection_requests')
    .where({ from_user_id: fromUserId, to_user_id: dto.toUserId, status: 'pending' })
    .first();
  if (existingPending) throw new AppError(409, 'Request already pending', 'STUDENT_CONNECT_REQUEST_PENDING');

  const [row] = await db('student_connection_requests')
    .insert({ from_user_id: fromUserId, to_user_id: dto.toUserId, message: dto.message, status: 'pending' })
    .returning('*');

  const senderProfile = await db('student_profiles').where({ user_id: fromUserId }).select('first_name').first() as
    { first_name: string } | undefined;
  await notificationsService.create(
    dto.toUserId,
    'STUDENT_CONNECTION_REQUEST',
    `${senderProfile?.first_name ?? 'A student'} sent you a connection request.`,
    row['id'] as string,
  );
  await logAudit(fromUserId, 'STUDENT_CONNECTION_REQUEST_SENT', { toUserId: dto.toUserId }, 'student_connection_requests', row['id'] as string);

  return mapConnectionRequestRow(row as Record<string, unknown>);
}

export async function listConnectionRequests(userId: string) {
  const [received, sent] = await Promise.all([
    db('student_connection_requests as r')
      .join('student_profiles as sp', 'r.from_user_id', 'sp.user_id')
      .where('r.to_user_id', userId)
      .orderBy('r.created_at', 'desc')
      .select('r.*', 'sp.first_name', 'sp.course', 'sp.photo_url', 'sp.verification_status'),
    db('student_connection_requests as r')
      .join('student_profiles as sp', 'r.to_user_id', 'sp.user_id')
      .where('r.from_user_id', userId)
      .orderBy('r.created_at', 'desc')
      .select('r.*', 'sp.first_name', 'sp.course', 'sp.photo_url', 'sp.verification_status'),
  ]);

  return {
    received: (received as Array<Record<string, unknown>>).map((r) => ({
      ...mapConnectionRequestRow(r), firstName: r['first_name'], course: r['course'],
      photoUrl: r['photo_url'], verified: r['verification_status'] === 'verified',
    })),
    sent: (sent as Array<Record<string, unknown>>).map((r) => ({
      ...mapConnectionRequestRow(r), firstName: r['first_name'], course: r['course'],
      photoUrl: r['photo_url'], verified: r['verification_status'] === 'verified',
    })),
  };
}

export async function acceptConnectionRequest(userId: string, requestId: string) {
  const request = await db('student_connection_requests').where({ id: requestId }).first() as Record<string, unknown> | undefined;
  if (!request) throw new AppError(404, 'Request not found', 'STUDENT_CONNECT_REQUEST_NOT_FOUND');
  if (request['to_user_id'] !== userId) throw new AppError(403, 'Not your request to accept', 'FORBIDDEN');
  if (request['status'] !== 'pending') throw new AppError(409, 'Request already actioned', 'STUDENT_CONNECT_REQUEST_ALREADY_ACTIONED');

  const fromUserId = request['from_user_id'] as string;
  const [userA, userB] = [fromUserId, userId].sort();

  // Branch point 4 (plan §1): one extra insert when the chat model is on,
  // in the same transaction as the connection itself.
  const connection = await db.transaction(async (trx) => {
    await trx('student_connection_requests').where({ id: requestId }).update({ status: 'accepted', responded_at: trx.fn.now() });
    const [row] = await trx('student_connections').insert({ user_a_id: userA, user_b_id: userB }).returning('*');
    if (isChatModel()) {
      await trx('student_chat_threads').insert({ connection_id: row['id'] });
    }
    return row as Record<string, unknown>;
  });

  const accepterProfile = await db('student_profiles').where({ user_id: userId }).select('first_name').first() as
    { first_name: string } | undefined;
  await notificationsService.create(
    fromUserId,
    'STUDENT_CONNECTION_ACCEPTED',
    `${accepterProfile?.first_name ?? 'A student'} accepted your connection request.`,
    connection['id'] as string,
  );
  await logAudit(userId, 'STUDENT_CONNECTION_ACCEPTED', { requestId }, 'student_connections', connection['id'] as string);

  return mapConnectionRow(connection);
}

export async function declineConnectionRequest(userId: string, requestId: string) {
  const request = await db('student_connection_requests').where({ id: requestId }).first() as Record<string, unknown> | undefined;
  if (!request) throw new AppError(404, 'Request not found', 'STUDENT_CONNECT_REQUEST_NOT_FOUND');
  if (request['to_user_id'] !== userId) throw new AppError(403, 'Not your request to decline', 'FORBIDDEN');
  if (request['status'] !== 'pending') throw new AppError(409, 'Request already actioned', 'STUDENT_CONNECT_REQUEST_ALREADY_ACTIONED');

  await db('student_connection_requests').where({ id: requestId }).update({ status: 'declined', responded_at: db.fn.now() });
  await logAudit(userId, 'STUDENT_CONNECTION_DECLINED', { requestId }, 'student_connection_requests', requestId);
  return { message: 'Request declined' };
}

export async function listConnections(userId: string) {
  const rows = await db('student_connections as c')
    .where((b) => b.where('c.user_a_id', userId).orWhere('c.user_b_id', userId))
    .select('c.*') as Array<Record<string, unknown>>;

  const otherUserIds = rows.map((r) => (r['user_a_id'] === userId ? r['user_b_id'] : r['user_a_id']) as string);
  const profiles = otherUserIds.length
    ? await db('student_profiles').whereIn('user_id', otherUserIds).select('user_id', 'first_name', 'course', 'photo_url', 'verification_status')
    : [];
  const profileByUserId = new Map((profiles as Array<Record<string, unknown>>).map((p) => [p['user_id'], p]));

  return rows.map((r) => {
    const otherUserId = (r['user_a_id'] === userId ? r['user_b_id'] : r['user_a_id']) as string;
    const profile = profileByUserId.get(otherUserId);
    return {
      ...mapConnectionRow(r),
      otherUserId,
      firstName: profile?.['first_name'] ?? null,
      course: profile?.['course'] ?? null,
      photoUrl: profile?.['photo_url'] ?? null,
      verified: profile?.['verification_status'] === 'verified',
    };
  });
}

// ============================================================
// Saved profiles
// ============================================================
export async function toggleSavedProfile(userId: string, savedUserId: string) {
  const existing = await db('student_saved_profiles').where({ user_id: userId, saved_user_id: savedUserId }).first() as
    Record<string, unknown> | undefined;

  if (existing) {
    await db('student_saved_profiles').where({ id: existing['id'] as string }).delete();
    await logAudit(userId, 'STUDENT_SAVED_TOGGLED', { savedUserId, action: 'unsaved' }, 'student_saved_profiles', existing['id'] as string);
    return { saved: false };
  }

  const [row] = await db('student_saved_profiles').insert({ user_id: userId, saved_user_id: savedUserId }).returning('*');
  await logAudit(userId, 'STUDENT_SAVED_TOGGLED', { savedUserId, action: 'saved' }, 'student_saved_profiles', row['id'] as string);
  return { saved: true };
}

export async function listSavedProfiles(userId: string) {
  const rows = await db('student_saved_profiles as s')
    .join('student_profiles as sp', 's.saved_user_id', 'sp.user_id')
    .where('s.user_id', userId)
    .orderBy('s.created_at', 'desc')
    .select('sp.*');
  return (rows as Array<Record<string, unknown>>).map((r) => mapPublicProfileRow(r));
}

// ============================================================
// Report / Block
// ============================================================
export async function createReport(reporterId: string, dto: CreateStudentReportDtoType) {
  const [row] = await db('student_reports')
    .insert({
      reporter_user_id: reporterId,
      target_user_id: dto.targetUserId,
      message_id: dto.messageId ?? null,
      reason: dto.reason,
      status: 'open',
    })
    .returning('*');

  await logAudit(reporterId, 'STUDENT_REPORT_FILED', { targetUserId: dto.targetUserId, reason: dto.reason }, 'student_reports', row['id'] as string);
  return { id: row['id'], status: row['status'] };
}

export async function blockUser(userId: string, blockedUserId: string) {
  if (userId === blockedUserId) throw new AppError(400, 'Cannot block yourself', 'STUDENT_CONNECT_SELF_BLOCK');

  await db('student_blocks')
    .insert({ blocker_user_id: userId, blocked_user_id: blockedUserId })
    .onConflict(['blocker_user_id', 'blocked_user_id'])
    .ignore();

  // Cancel any pending request between the pair, either direction — a
  // block should sever an in-flight request, not leave it dangling.
  await db('student_connection_requests')
    .where({ status: 'pending' })
    .andWhere((b) => b.where({ from_user_id: userId, to_user_id: blockedUserId })
      .orWhere({ from_user_id: blockedUserId, to_user_id: userId }))
    .update({ status: 'declined', responded_at: db.fn.now() });

  await logAudit(userId, 'STUDENT_USER_BLOCKED', { blockedUserId }, 'student_blocks', blockedUserId);
  return { message: 'User blocked' };
}

// ============================================================
// Chat (Model B only) — every function starts with assertChatModelEnabled()
// ============================================================
async function assertThreadParticipant(userId: string, threadId: string): Promise<Record<string, unknown>> {
  const thread = await db('student_chat_threads as t')
    .join('student_connections as c', 't.connection_id', 'c.id')
    .where('t.id', threadId)
    .select('c.user_a_id', 'c.user_b_id')
    .first() as Record<string, unknown> | undefined;
  if (!thread) throw new AppError(404, 'Thread not found', 'STUDENT_CONNECT_THREAD_NOT_FOUND');
  if (thread['user_a_id'] !== userId && thread['user_b_id'] !== userId) {
    throw new AppError(403, 'Not a participant in this thread', 'FORBIDDEN');
  }
  return thread;
}

export async function listChatThreads(userId: string) {
  assertChatModelEnabled();

  const threads = await db('student_chat_threads as t')
    .join('student_connections as c', 't.connection_id', 'c.id')
    .where((b) => b.where('c.user_a_id', userId).orWhere('c.user_b_id', userId))
    .select('t.id as thread_id', 'c.user_a_id', 'c.user_b_id') as Array<Record<string, unknown>>;

  const results = await Promise.all(threads.map(async (t) => {
    const otherUserId = (t['user_a_id'] === userId ? t['user_b_id'] : t['user_a_id']) as string;
    const [profile, lastMessage, unreadRow] = await Promise.all([
      db('student_profiles').where({ user_id: otherUserId }).select('first_name', 'course').first() as
        Promise<{ first_name: string; course: string } | undefined>,
      db('student_chat_messages').where({ thread_id: t['thread_id'] }).orderBy('created_at', 'desc').first() as
        Promise<{ body: string; created_at: string } | undefined>,
      db('student_chat_messages')
        .where({ thread_id: t['thread_id'], read_at: null })
        .andWhereNot('sender_user_id', userId)
        .count({ total: '*' })
        .first() as Promise<{ total: string | number } | undefined>,
    ]);

    return {
      id: t['thread_id'],
      otherUserId,
      firstName: profile?.first_name ?? null,
      course: profile?.course ?? null,
      lastMessagePreview: lastMessage?.body ?? null,
      lastMessageAt: lastMessage?.created_at ?? null,
      unreadCount: Number(unreadRow?.total ?? 0),
    };
  }));

  return results.sort((a, b) => {
    const at = a.lastMessageAt ? new Date(a.lastMessageAt as string).getTime() : 0;
    const bt = b.lastMessageAt ? new Date(b.lastMessageAt as string).getTime() : 0;
    return bt - at;
  });
}

export async function listChatMessages(userId: string, threadId: string, query: ListChatMessagesQueryDtoType) {
  assertChatModelEnabled();
  await assertThreadParticipant(userId, threadId);

  const qb = db('student_chat_messages').where({ thread_id: threadId }).orderBy('created_at', 'desc').limit(query.limit ?? 30);
  if (query.before) qb.andWhere('created_at', '<', query.before);
  const rows = await qb;

  return (rows as Array<Record<string, unknown>>).reverse().map(mapChatMessageRow);
}

export async function sendChatMessage(userId: string, threadId: string, text: string) {
  assertChatModelEnabled();
  const thread = await assertThreadParticipant(userId, threadId);
  const recipientId = (thread['user_a_id'] === userId ? thread['user_b_id'] : thread['user_a_id']) as string;

  const [row] = await db('student_chat_messages')
    .insert({ thread_id: threadId, sender_user_id: userId, body: text })
    .returning('*');

  const senderProfile = await db('student_profiles').where({ user_id: userId }).select('first_name').first() as
    { first_name: string } | undefined;
  await notificationsService.create(
    recipientId,
    'STUDENT_CHAT_MESSAGE',
    `${senderProfile?.first_name ?? 'A student'} sent you a message.`,
    threadId,
  );
  await logAudit(userId, 'STUDENT_CHAT_MESSAGE_SENT', {}, 'student_chat_messages', row['id'] as string);

  return mapChatMessageRow(row as Record<string, unknown>);
}

export async function markThreadRead(userId: string, threadId: string) {
  assertChatModelEnabled();
  await assertThreadParticipant(userId, threadId);

  await db('student_chat_messages')
    .where({ thread_id: threadId, read_at: null })
    .andWhereNot('sender_user_id', userId)
    .update({ read_at: db.fn.now() });

  return { message: 'Marked as read' };
}

// ============================================================
// Admin — same router/file, inline authorize('ADMIN'), matching every
// other module's convention (no /api/admin namespace exists in this repo).
// ============================================================
export async function listVerificationQueue(query: VerificationQueueQueryDtoType) {
  const { page, limit, search, country, dateFrom, dateTo, sortBy, sortDir } = query;
  const offset = (page - 1) * limit;

  const applyFilters = (qb: Knex.QueryBuilder) => {
    qb.where('sp.verification_status', 'pending');
    if (search) {
      const term = `%${search}%`;
      qb.andWhere((b) => {
        b.whereILike('sp.first_name', term)
          .orWhereILike('u.display_name', term)
          .orWhereILike('u.user_name', term)
          .orWhereILike('sp.course', term)
          .orWhereILike('univ.name', term)
          .orWhereILike('sp.university_free_text', term);
      });
    }
    if (country) qb.andWhereILike('c.name', `%${country}%`);
    if (dateFrom) qb.andWhere('sp.created_at', '>=', dateFrom);
    if (dateTo) qb.andWhere('sp.created_at', '<=', `${dateTo}T23:59:59.999Z`);
  };

  const baseQuery = () => db('student_profiles as sp')
    .join('users as u', 'sp.user_id', 'u.id')
    .leftJoin('master_universities as univ', 'sp.university_id', 'univ.id')
    .leftJoin('master_countries as c', 'sp.country_id', 'c.id');

  const sortColumn = sortBy === 'name' ? 'sp.first_name'
    : sortBy === 'submitter' ? 'u.display_name'
    : sortBy === 'country' ? 'c.name'
    : 'sp.created_at';

  const dataQuery = baseQuery()
    .leftJoin('master_countries as prev', 'sp.previous_country_id', 'prev.id')
    .leftJoin('master_states as st', 'sp.region_id', 'st.id')
    .leftJoin('master_cities as ct', 'sp.city_id', 'ct.id')
    .select(
      'sp.*', 'u.user_name', 'u.display_name', 'u.avatar', 'u.email',
      'univ.name as university_name', 'c.name as country_name', 'prev.name as previous_country_name',
      'st.name as region_name', 'ct.name as city_name',
    )
    .orderBy(sortColumn, sortDir)
    .limit(limit)
    .offset(offset);
  const countQuery = baseQuery().count({ total: '*' });
  applyFilters(dataQuery);
  applyFilters(countQuery);

  const [rows, countRows] = await Promise.all([dataQuery, countQuery]);
  const total = Number((countRows[0] as { total: string | number })?.total ?? 0);

  return {
    data: (rows as Array<Record<string, unknown>>).map((r) => ({
      ...mapProfileRow(r),
      // Same NEEDS_INFO convention the other Approval-page lists use: a row
      // waiting on the student to resubmit is shown read-only.
      status: r['last_rejection_reason'] ? 'NEEDS_INFO' : 'PENDING',
      user: { id: r['user_id'], userName: r['user_name'], displayName: r['display_name'], avatar: r['avatar'] },
      displayName: r['display_name'],
      avatar: r['avatar'],
      email: r['email'],
      universityName: r['university_name'] ?? r['university_free_text'],
      countryName: r['country_name'],
      previousCountryName: r['previous_country_name'],
      regionName: r['region_name'],
      cityName: r['city_name'] ?? r['city_free_text'],
      verificationDocument: documentMeta(r),
    })),
    total,
    page,
    limit,
    totalPages: Math.ceil(total / limit),
  };
}

/** Actionable rows only (NEEDS_INFO rows wait on the student), matching the
 * other Approval tabs' badge semantics. */
export async function getVerificationQueueCount() {
  const [{ total }] = await db('student_profiles')
    .where('verification_status', 'pending')
    .whereNull('last_rejection_reason')
    .count({ total: '*' });
  return { count: Number(total) };
}

export async function approveVerification(userId: string, adminId: string) {
  const profile = await db('student_profiles').where({ user_id: userId }).first() as Record<string, unknown> | undefined;
  if (!profile) throw new AppError(404, 'Student profile not found', 'STUDENT_PROFILE_NOT_FOUND');

  await db('student_profiles').where({ user_id: userId }).update({ verification_status: 'verified', last_rejection_reason: null });
  await notificationsService.create(
    userId,
    'STUDENT_VERIFICATION_APPROVED',
    'Your student verification has been approved — the Verified Student badge is now live.',
  );
  await logAudit(adminId, 'STUDENT_VERIFICATION_APPROVED', {}, 'student_profiles', profile['id'] as string);
  return { message: 'Verification approved' };
}

export async function rejectVerification(userId: string, adminId: string, reason: string) {
  const profile = await db('student_profiles').where({ user_id: userId }).first() as Record<string, unknown> | undefined;
  if (!profile) throw new AppError(404, 'Student profile not found', 'STUDENT_PROFILE_NOT_FOUND');

  await db('student_profiles').where({ user_id: userId }).update({ last_rejection_reason: reason });
  await notificationsService.create(
    userId,
    'STUDENT_VERIFICATION_REJECTED',
    `More information is needed to verify your student profile: ${reason}`,
  );
  await logAudit(adminId, 'STUDENT_VERIFICATION_REJECTED', { reason }, 'student_profiles', profile['id'] as string);
  return { message: 'Marked as needing more information' };
}

export async function getThreadForModeration(adminId: string, threadId: string) {
  assertChatModelEnabled();
  const thread = await db('student_chat_threads').where({ id: threadId }).first();
  if (!thread) throw new AppError(404, 'Thread not found', 'STUDENT_CONNECT_THREAD_NOT_FOUND');

  const messages = await db('student_chat_messages').where({ thread_id: threadId }).orderBy('created_at', 'asc');
  await logAudit(adminId, 'STUDENT_CHAT_THREAD_VIEWED_BY_ADMIN', {}, 'student_chat_threads', threadId);

  return (messages as Array<Record<string, unknown>>).map(mapChatMessageRow);
}

// ============================================================
// Admin — Student Module (overview / directory / reports)
// ============================================================
async function countOf(qb: Knex.QueryBuilder): Promise<number> {
  const [row] = await qb.count({ total: '*' });
  return Number((row as { total: string | number } | undefined)?.total ?? 0);
}

export async function getAdminStats() {
  const [
    total, verified, pending, needsInfo, inactive, mentors,
    connections, pendingRequests, openReports, chatThreads,
  ] = await Promise.all([
    countOf(db('student_profiles')),
    countOf(db('student_profiles').where('verification_status', 'verified')),
    countOf(db('student_profiles').where('verification_status', 'pending').whereNull('last_rejection_reason')),
    countOf(db('student_profiles').where('verification_status', 'pending').whereNotNull('last_rejection_reason')),
    countOf(db('student_profiles').where('is_active', false)),
    countOf(db('student_profiles').where('mentor_available', true)),
    countOf(db('student_connections')),
    countOf(db('student_connection_requests').where('status', 'pending')),
    countOf(db('student_reports').where('status', 'open')),
    isChatModel() ? countOf(db('student_chat_threads')) : Promise.resolve(null),
  ]);

  const [byCountry, byStudyLevel] = await Promise.all([
    db('student_profiles as sp')
      .leftJoin('master_countries as c', 'sp.country_id', 'c.id')
      .groupBy('c.name')
      .select('c.name as country')
      .count({ total: '*' })
      .orderBy('total', 'desc')
      .limit(5) as unknown as Promise<Array<{ country: string | null; total: string | number }>>,
    db('student_profiles')
      .groupBy('study_level')
      .select('study_level')
      .count({ total: '*' })
      .orderBy('total', 'desc') as unknown as Promise<Array<{ study_level: string; total: string | number }>>,
  ]);

  return {
    total, verified, pending, needsInfo, inactive, mentors,
    connections, pendingRequests, openReports, chatThreads,
    chatEnabled: isChatModel(),
    topCountries: byCountry.map((r) => ({ name: r.country ?? '—', count: Number(r.total) })),
    studyLevels: byStudyLevel.map((r) => ({ name: r.study_level, count: Number(r.total) })),
  };
}

function mapAdminStudentRow(r: Record<string, unknown>) {
  return {
    ...mapProfileRow(r),
    status: r['verification_status'] === 'verified' ? 'verified'
      : r['last_rejection_reason'] ? 'needs_info' : 'pending',
    displayName: r['display_name'],
    userName: r['user_name'],
    email: r['email'],
    avatar: r['avatar'],
    universityName: r['university_name'] ?? r['university_free_text'],
    countryName: r['country_name'],
    verificationDocument: documentMeta(r),
  };
}

export async function adminListStudents(query: AdminListStudentsQueryDtoType) {
  const { page, limit, search, status, active, countryId, studyLevel, mentorOnly, sortBy, sortDir } = query;
  const offset = (page - 1) * limit;

  const applyFilters = (qb: Knex.QueryBuilder) => {
    if (search) {
      const term = `%${search}%`;
      qb.where((b) => {
        b.whereILike('sp.first_name', term)
          .orWhereILike('u.display_name', term)
          .orWhereILike('u.user_name', term)
          .orWhereILike('u.email', term)
          .orWhereILike('sp.course', term)
          .orWhereILike('univ.name', term)
          .orWhereILike('sp.university_free_text', term);
      });
    }
    if (status === 'verified') qb.where('sp.verification_status', 'verified');
    if (status === 'pending') qb.where('sp.verification_status', 'pending').whereNull('sp.last_rejection_reason');
    if (status === 'needs_info') qb.where('sp.verification_status', 'pending').whereNotNull('sp.last_rejection_reason');
    if (active) qb.where('sp.is_active', active === 'true');
    if (countryId) qb.where('sp.country_id', countryId);
    if (studyLevel) qb.where('sp.study_level', studyLevel);
    if (mentorOnly === 'true') qb.where('sp.mentor_available', true);
  };

  const baseQuery = () => db('student_profiles as sp')
    .join('users as u', 'sp.user_id', 'u.id')
    .leftJoin('master_universities as univ', 'sp.university_id', 'univ.id')
    .leftJoin('master_countries as c', 'sp.country_id', 'c.id');

  const sortColumn = sortBy === 'name' ? 'sp.first_name'
    : sortBy === 'country' ? 'c.name'
    : sortBy === 'status' ? 'sp.verification_status'
    : 'sp.created_at';

  const dataQuery = baseQuery()
    .select('sp.*', 'u.user_name', 'u.display_name', 'u.avatar', 'u.email',
      'univ.name as university_name', 'c.name as country_name')
    .orderBy(sortColumn, sortDir)
    .limit(limit)
    .offset(offset);
  const countQuery = baseQuery().count({ total: '*' });
  applyFilters(dataQuery);
  applyFilters(countQuery);

  const [rows, countRows] = await Promise.all([dataQuery, countQuery]);
  const total = Number((countRows[0] as { total: string | number })?.total ?? 0);

  return {
    data: (rows as Array<Record<string, unknown>>).map(mapAdminStudentRow),
    total,
    page,
    limit,
    totalPages: Math.ceil(total / limit),
  };
}

export async function adminGetStudent(userId: string) {
  const row = await db('student_profiles as sp')
    .join('users as u', 'sp.user_id', 'u.id')
    .leftJoin('master_universities as univ', 'sp.university_id', 'univ.id')
    .leftJoin('master_countries as c', 'sp.country_id', 'c.id')
    .leftJoin('master_countries as prev', 'sp.previous_country_id', 'prev.id')
    .leftJoin('master_states as st', 'sp.region_id', 'st.id')
    .leftJoin('master_cities as ct', 'sp.city_id', 'ct.id')
    .where('sp.user_id', userId)
    .select('sp.*', 'u.user_name', 'u.display_name', 'u.avatar', 'u.email',
      'univ.name as university_name', 'c.name as country_name', 'prev.name as previous_country_name',
      'st.name as region_name', 'ct.name as city_name')
    .first() as Record<string, unknown> | undefined;
  if (!row) throw new AppError(404, 'Student profile not found', 'STUDENT_PROFILE_NOT_FOUND');

  const [connections, reportsReceived, reportsFiled] = await Promise.all([
    countOf(db('student_connections').where((b) => b.where('user_a_id', userId).orWhere('user_b_id', userId))),
    countOf(db('student_reports').where('target_user_id', userId)),
    countOf(db('student_reports').where('reporter_user_id', userId)),
  ]);

  return {
    ...mapAdminStudentRow(row),
    previousCountryName: row['previous_country_name'],
    regionName: row['region_name'],
    cityName: row['city_name'] ?? row['city_free_text'],
    connectionsCount: connections,
    reportsReceivedCount: reportsReceived,
    reportsFiledCount: reportsFiled,
  };
}

export async function adminSetStudentActive(userId: string, adminId: string, isActive: boolean) {
  const profile = await db('student_profiles').where({ user_id: userId }).first() as Record<string, unknown> | undefined;
  if (!profile) throw new AppError(404, 'Student profile not found', 'STUDENT_PROFILE_NOT_FOUND');

  await db('student_profiles').where({ user_id: userId }).update({ is_active: isActive, updated_at: db.fn.now() });
  await logAudit(adminId, isActive ? 'STUDENT_PROFILE_ACTIVATED' : 'STUDENT_PROFILE_DEACTIVATED', {}, 'student_profiles', profile['id'] as string);
  return { message: isActive ? 'Student profile activated' : 'Student profile deactivated' };
}

export async function adminRevokeVerification(userId: string, adminId: string, reason: string) {
  const profile = await db('student_profiles').where({ user_id: userId }).first() as Record<string, unknown> | undefined;
  if (!profile) throw new AppError(404, 'Student profile not found', 'STUDENT_PROFILE_NOT_FOUND');
  if (profile['verification_status'] !== 'verified') {
    throw new AppError(400, 'Student is not verified', 'STUDENT_NOT_VERIFIED');
  }

  // Back to pending WITH a reason → lands in the Approval queue as
  // NEEDS_INFO until the student updates their profile (same path as
  // "request more info"), so the existing REJECTED notification type fits.
  await db('student_profiles').where({ user_id: userId }).update({
    verification_status: 'pending',
    last_rejection_reason: reason,
    updated_at: db.fn.now(),
  });
  await notificationsService.create(
    userId,
    'STUDENT_VERIFICATION_REJECTED',
    `Your Verified Student badge has been removed until more information is provided: ${reason}`,
  );
  await logAudit(adminId, 'STUDENT_VERIFICATION_REVOKED', { reason }, 'student_profiles', profile['id'] as string);
  return { message: 'Verification revoked' };
}

export async function adminListReports(query: AdminListReportsQueryDtoType) {
  const { page, limit, search, status, reason, sortDir } = query;
  const offset = (page - 1) * limit;

  const applyFilters = (qb: Knex.QueryBuilder) => {
    if (status) qb.where('r.status', status);
    if (reason) qb.where('r.reason', reason);
    if (search) {
      const term = `%${search}%`;
      qb.where((b) => {
        b.whereILike('ru.display_name', term)
          .orWhereILike('ru.user_name', term)
          .orWhereILike('tu.display_name', term)
          .orWhereILike('tu.user_name', term)
          .orWhereILike('tp.first_name', term);
      });
    }
  };

  const baseQuery = () => db('student_reports as r')
    .join('users as ru', 'r.reporter_user_id', 'ru.id')
    .join('users as tu', 'r.target_user_id', 'tu.id')
    .leftJoin('student_profiles as tp', 'r.target_user_id', 'tp.user_id');

  const dataQuery = baseQuery()
    .leftJoin('users as au', 'r.resolved_by', 'au.id')
    .leftJoin('student_chat_messages as m', 'r.message_id', 'm.id')
    .select(
      'r.*',
      'ru.display_name as reporter_display_name', 'ru.user_name as reporter_user_name', 'ru.avatar as reporter_avatar',
      'tu.display_name as target_display_name', 'tu.user_name as target_user_name', 'tu.avatar as target_avatar',
      'tp.first_name as target_first_name', 'tp.is_active as target_is_active',
      'au.display_name as resolved_by_name',
      'm.thread_id as message_thread_id', 'm.body as message_body',
    )
    .orderBy('r.created_at', sortDir)
    .limit(limit)
    .offset(offset);
  const countQuery = baseQuery().count({ total: '*' });
  applyFilters(dataQuery);
  applyFilters(countQuery);

  const [rows, countRows] = await Promise.all([dataQuery, countQuery]);
  const total = Number((countRows[0] as { total: string | number })?.total ?? 0);

  return {
    data: (rows as Array<Record<string, unknown>>).map((r) => ({
      id: r['id'],
      reason: r['reason'],
      status: r['status'],
      createdAt: r['created_at'],
      resolvedAt: r['resolved_at'],
      resolvedByName: r['resolved_by_name'],
      adminNote: r['admin_note'],
      messageId: r['message_id'],
      messageThreadId: r['message_thread_id'],
      messagePreview: r['message_body'],
      reporter: {
        id: r['reporter_user_id'], displayName: r['reporter_display_name'],
        userName: r['reporter_user_name'], avatar: r['reporter_avatar'],
      },
      target: {
        id: r['target_user_id'], displayName: r['target_display_name'],
        userName: r['target_user_name'], avatar: r['target_avatar'],
        firstName: r['target_first_name'], isActive: r['target_is_active'],
      },
    })),
    total,
    page,
    limit,
    totalPages: Math.ceil(total / limit),
  };
}

export async function adminResolveReport(reportId: string, adminId: string, dto: AdminResolveReportDtoType) {
  const report = await db('student_reports').where({ id: reportId }).first() as Record<string, unknown> | undefined;
  if (!report) throw new AppError(404, 'Report not found', 'STUDENT_REPORT_NOT_FOUND');

  await db('student_reports').where({ id: reportId }).update({
    status: dto.status,
    admin_note: dto.adminNote || null,
    resolved_by: adminId,
    resolved_at: db.fn.now(),
    updated_at: db.fn.now(),
  });

  if (dto.deactivateTarget) {
    await db('student_profiles').where({ user_id: report['target_user_id'] }).update({ is_active: false, updated_at: db.fn.now() });
  }

  await logAudit(
    adminId,
    dto.status === 'reviewed' ? 'STUDENT_REPORT_REVIEWED' : 'STUDENT_REPORT_DISMISSED',
    { adminNote: dto.adminNote, deactivatedTarget: dto.deactivateTarget },
    'student_reports',
    reportId,
  );
  return { message: 'Report updated' };
}

// ============================================================
// Verification document (optional proof of student status).
// Stored OUTSIDE the public /uploads static root, one folder per user, and
// only ever streamed back to its owner or an admin — never linked publicly.
// A small JSON sidecar keeps the original filename / MIME for display.
// ============================================================
const VERIFICATION_DOCS_DIR = path.resolve(path.dirname(UPLOADS_BASE), 'private-uploads', 'student-verification');

const DOCUMENT_EXT_BY_MIME: Record<string, string> = {
  'application/pdf': 'pdf',
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
};

interface StoredDocument { file: string; name: string; mimeType: string }

function userDocsDir(userId: string): string {
  // userId is a UUID from the verified JWT, but keep the join traversal-proof anyway.
  return path.join(VERIFICATION_DOCS_DIR, path.basename(userId));
}

export async function uploadVerificationDocument(userId: string, file: Express.Multer.File | undefined) {
  if (!file?.buffer) throw new AppError(400, 'No file uploaded', 'NO_FILE_UPLOADED');

  const ext = DOCUMENT_EXT_BY_MIME[file.mimetype];
  if (!ext) throw new AppError(400, 'Upload a PDF, JPG, PNG or WebP file', 'STUDENT_DOCUMENT_INVALID_TYPE');

  // Check the bytes, not just the claimed MIME type.
  if (ext === 'pdf') {
    if (file.buffer.subarray(0, 5).toString('latin1') !== '%PDF-') {
      throw new AppError(400, 'The file is not a valid PDF', 'STUDENT_DOCUMENT_INVALID_TYPE');
    }
  } else {
    const result = await FileValidationService.validateImage(file.buffer, file.mimetype);
    if (!result.valid) throw new AppError(400, result.error ?? 'Invalid image', 'STUDENT_DOCUMENT_INVALID_TYPE');
  }

  const dir = userDocsDir(userId);
  await fs.mkdir(dir, { recursive: true });
  const filename = `${uuidv4()}.${ext}`;
  const originalName = path.basename(file.originalname || `document.${ext}`).slice(0, 255);

  await fs.writeFile(path.join(dir, filename), file.buffer);
  await fs.writeFile(path.join(dir, `${filename}.json`), JSON.stringify({ name: originalName, mimeType: file.mimetype }));

  return { document: filename, name: originalName, mimeType: file.mimetype, size: file.size };
}

/** Confirms `filename` was uploaded by THIS user (it must exist in their own
 * folder), so a profile can never reference someone else's document. */
async function resolveVerificationDocument(userId: string, filename: string): Promise<StoredDocument> {
  const base = path.basename(filename);
  const dir = userDocsDir(userId);
  try {
    await fs.access(path.join(dir, base));
    const meta = JSON.parse(await fs.readFile(path.join(dir, `${base}.json`), 'utf8')) as { name?: string; mimeType?: string };
    return { file: base, name: meta.name ?? base, mimeType: meta.mimeType ?? 'application/octet-stream' };
  } catch {
    throw new AppError(400, 'Verification document not found — please upload it again', 'STUDENT_DOCUMENT_NOT_FOUND');
  }
}

/** Owner or ADMIN only; everyone else gets a 404 (not 403) so the endpoint
 * doesn't reveal whether another student attached a document. */
export async function getVerificationDocumentFile(requester: { sub: string; role: string }, targetUserId: string) {
  if (requester.sub !== targetUserId && requester.role !== 'ADMIN') {
    throw new AppError(404, 'Document not found', 'STUDENT_DOCUMENT_NOT_FOUND');
  }

  const row = await db('student_profiles').where({ user_id: targetUserId })
    .select('id', 'verification_document', 'verification_document_name', 'verification_document_mime')
    .first() as Record<string, string | null> | undefined;
  if (!row?.['verification_document']) throw new AppError(404, 'Document not found', 'STUDENT_DOCUMENT_NOT_FOUND');

  const absPath = path.join(userDocsDir(targetUserId), path.basename(row['verification_document']));
  try {
    await fs.access(absPath);
  } catch {
    throw new AppError(404, 'Document not found', 'STUDENT_DOCUMENT_NOT_FOUND');
  }

  if (requester.sub !== targetUserId) {
    await logAudit(requester.sub, 'STUDENT_DOCUMENT_VIEWED_BY_ADMIN', {}, 'student_profiles', row['id'] as string);
  }

  return {
    absPath,
    name: row['verification_document_name'] ?? 'document',
    mimeType: row['verification_document_mime'] ?? 'application/octet-stream',
  };
}
