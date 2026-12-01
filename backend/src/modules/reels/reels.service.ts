import type { Knex } from 'knex';
import db from '../../config/db';
import { env } from '../../config/env';
import { AppError } from '../../middleware/errorHandler';
import { logAudit } from '../../services/audit.service';
import { escapeLike } from '../../common/like';
import { contentChanged } from '../../common/moderation';
import { isAdminRole } from '../../common/roles';
import { getUsableTrack } from './reels.tracks';
import * as notificationsService from '../notifications/notifications.service';
import * as reportsService from '../reports/reports.service';
import {
  deleteReelMedia,
  deleteReelSource,
  isSafeReelFile,
  mediaRef,
  moveReelMedia,
  publicMediaUrl,
  signReelMediaToken,
} from '../../services/reel-storage.service';
import type { ObjectRef } from '../../services/storage';
import {
  FOR_YOU_FEATURED_BOOST,
  FOR_YOU_FRESHNESS_HOURS,
  FOR_YOU_PER_CREATOR,
  FOR_YOU_PRIOR_HITS,
  FOR_YOU_PRIOR_VIEWS,
  FOR_YOU_WEIGHTS,
  REEL_CAPTION_MAX,
  REEL_COMMENT_MAX,
  REEL_HASHTAG_MAX_COUNT,
  REEL_MIN_HEIGHT,
  REEL_MIN_WIDTH,
  REEL_SEEN_WINDOW_DAYS,
  REEL_VIEW_DEDUPE_HOURS,
  REEL_VIEW_MIN_WATCH_MS,
  TRENDING_GRAVITY,
  TRENDING_WEIGHTS,
  TRENDING_WINDOW_DAYS,
} from './reels.constants';
import type {
  AdminListReelsQueryDtoType,
  CreateReelCategoryDtoType,
  FeedQueryDtoType,
  MyReelsQueryDtoType,
  RecordViewDtoType,
  SearchReelsQueryDtoType,
  UpdateReelCategoryDtoType,
  UpdateReelDtoType,
  UploadReelDtoType,
} from './reels.dto';

type Row = Record<string, unknown>;

/** Who is asking. `id` is unset for guests. */
export interface Viewer {
  id?: string;
  isAdmin: boolean;
}

const NOT_FOUND = () => new AppError(404, 'Reel not found', 'REEL_NOT_FOUND');

// Timestamps used as pagination cursors are truncated to milliseconds, because
// that is all a JS Date (and so the cursor) can carry — a microsecond-precise
// column would let a row fall between two pages.
const NOW_MS = () => db.raw("date_trunc('milliseconds', now())");

// ---------------------------------------------------------------------------
// Config
// ---------------------------------------------------------------------------

let ffmpegAvailable = false;

/** Set by the processing worker once it has checked for ffmpeg at startup. */
export function setFfmpegAvailable(value: boolean): void {
  ffmpegAvailable = value;
}

export function getConfig() {
  return {
    enabled: env.REELS_ENABLED,
    // False when publishing is switched off or the server cannot transcode.
    uploadsEnabled: env.REELS_ENABLED && env.REELS_PUBLISHING_ENABLED && ffmpegAvailable,
    maxDurationSec: env.REEL_MAX_DURATION_SEC,
    maxUploadBytes: env.REEL_MAX_UPLOAD_BYTES,
    captionMaxLength: REEL_CAPTION_MAX,
    commentMaxLength: REEL_COMMENT_MAX,
    maxHashtags: REEL_HASHTAG_MAX_COUNT,
    acceptedMimeTypes: ['video/mp4', 'video/webm', 'video/quicktime'],
    viewMinWatchMs: REEL_VIEW_MIN_WATCH_MS,
    minWidth: REEL_MIN_WIDTH,
    minHeight: REEL_MIN_HEIGHT,
  };
}

// ---------------------------------------------------------------------------
// Cursors
// ---------------------------------------------------------------------------

function encodeCursor(value: Record<string, unknown>): string {
  return Buffer.from(JSON.stringify(value), 'utf8').toString('base64url');
}

function decodeCursor(cursor: string | undefined): Record<string, unknown> | null {
  if (!cursor) return null;
  try {
    const parsed = JSON.parse(Buffer.from(cursor, 'base64url').toString('utf8')) as unknown;
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) return parsed as Record<string, unknown>;
  } catch {
    // fall through
  }
  throw new AppError(400, 'Invalid cursor', 'INVALID_CURSOR');
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Reads a `{ t, id }` keyset cursor, rejecting anything that is not one. */
function readKeysetCursor(cursor: string | undefined): { t: Date; id: string } | null {
  const decoded = decodeCursor(cursor);
  if (!decoded) return null;
  const t = new Date(String(decoded['t']));
  const id = String(decoded['id']);
  if (Number.isNaN(t.getTime()) || !UUID.test(id)) throw new AppError(400, 'Invalid cursor', 'INVALID_CURSOR');
  return { t, id };
}

function readOffsetCursor(cursor: string | undefined): { offset: number; snapshot: Date } {
  const decoded = decodeCursor(cursor);
  if (!decoded) return { offset: 0, snapshot: new Date() };
  const offset = Number(decoded['o']);
  const snapshot = new Date(String(decoded['s']));
  if (!Number.isInteger(offset) || offset < 0 || offset > 5000 || Number.isNaN(snapshot.getTime())) {
    throw new AppError(400, 'Invalid cursor', 'INVALID_CURSOR');
  }
  return { offset, snapshot };
}

// ---------------------------------------------------------------------------
// Reading + shaping reels
// ---------------------------------------------------------------------------

function reelQuery(): Knex.QueryBuilder {
  return db('reels as r')
    .join('users as u', 'r.user_id', 'u.id')
    .leftJoin('reel_categories as c', 'r.category_id', 'c.id')
    .select(
      'r.*',
      'u.user_name',
      'u.display_name',
      'u.avatar',
      'u.is_trusted',
      'u.role',
      'u.is_private',
      'c.name as category_name',
      'c.slug as category_slug',
    );
}

/**
 * The rule every public surface (feeds, explore, search, share page) applies:
 * approved, public, not deleted, by an account in good standing, and not by
 * someone the viewer has blocked.
 */
function wherePubliclyVisible(qb: Knex.QueryBuilder, viewerId?: string): void {
  qb.where('r.status', 'APPROVED')
    .where('r.visibility', 'PUBLIC')
    .whereNull('r.deleted_at')
    .whereNotNull('r.video_file')
    .where('u.is_blocked', false)
    .where('u.is_active', true);
  if (viewerId) {
    qb.whereNotIn('r.user_id', db('user_blocks').select('blocked_id').where('blocker_id', viewerId));
  }
}

function isPubliclyVisibleRow(row: Row): boolean {
  return row['status'] === 'APPROVED' && row['visibility'] === 'PUBLIC' && !row['deleted_at'];
}

interface ReelExtras {
  hashtags: string[];
  isLiked: boolean;
  isSaved: boolean;
  processingError?: string | null;
  followStatus: 'NONE' | 'PENDING' | 'ACCEPTED';
}

function formatReel(row: Row, extras: ReelExtras, viewer: Viewer) {
  const id = row['id'] as string;
  const isOwner = !!viewer.id && row['user_id'] === viewer.id;
  const privileged = isOwner || viewer.isAdmin;

  let videoUrl: string | null = null;
  let coverUrl: string | null = null;
  if (isSafeReelFile(row['video_file'])) {
    if (row['is_public_media']) {
      videoUrl = publicMediaUrl(row['video_file']);
      coverUrl = isSafeReelFile(row['cover_file']) ? publicMediaUrl(row['cover_file']) : null;
    } else if (privileged) {
      const token = signReelMediaToken(id);
      videoUrl = `/api/reels/${id}/media?token=${token}`;
      coverUrl = isSafeReelFile(row['cover_file']) ? `/api/reels/${id}/cover?token=${token}` : null;
    }
  }

  return {
    id,
    caption: row['caption'],
    hashtags: extras.hashtags,
    category: row['category_id']
      ? { id: row['category_id'], name: row['category_name'], slug: row['category_slug'] }
      : null,
    location: row['location'] ?? null,
    visibility: row['visibility'],
    status: row['status'],
    // Moderation detail is only for the creator and admins.
    rejectionReason: privileged ? (row['rejection_reason'] ?? null) : null,
    processingError: privileged ? (extras.processingError ?? null) : null,
    sourceWidth: privileged ? (row['source_width'] ?? null) : null,
    sourceHeight: privileged ? (row['source_height'] ?? null) : null,
    publishWhenReady: privileged ? !!row['publish_when_ready'] : false,
    videoUrl,
    coverUrl,
    durationMs: row['duration_ms'] ?? null,
    width: row['width'] ?? null,
    height: row['height'] ?? null,
    aspectRatio: row['aspect_ratio'] != null ? Number(row['aspect_ratio']) : null,
    coverFocusX: Number(row['cover_focus_x'] ?? 50),
    coverFocusY: Number(row['cover_focus_y'] ?? 50),
    isMuted: !!row['is_muted'],
    music: row['track_title']
      ? { id: row['track_id'] ?? null, title: row['track_title'], artist: row['track_artist'], credit: row['track_credit'] ?? null }
      : null,
    isFeatured: !!row['is_featured'],
    counts: {
      likes: Number(row['like_count']),
      comments: Number(row['comment_count']),
      saves: Number(row['save_count']),
      views: Number(row['view_count']),
      shares: Number(row['share_count']),
    },
    isLiked: extras.isLiked,
    isSaved: extras.isSaved,
    isOwner,
    user: {
      id: row['user_id'],
      userName: row['user_name'],
      displayName: row['display_name'],
      avatar: row['avatar'],
      isTrusted: row['is_trusted'],
      // Admin/super-admin authors can't be followed at all (see users.service.ts::followUser) —
      // the client hides the Follow button entirely when this is true.
      isAdmin: isAdminRole(row['role'] as string | undefined),
      isPrivate: !!row['is_private'],
      isFollowing: extras.followStatus === 'ACCEPTED',
      followStatus: extras.followStatus,
    },
    publishedAt: row['published_at'] ?? null,
    createdAt: row['created_at'],
    updatedAt: row['updated_at'],
    deletedAt: viewer.isAdmin ? (row['deleted_at'] ?? null) : undefined,
  };
}

/** Attaches hashtags and the viewer's like/save state to a page of rows. */
async function hydrate(rows: Row[], viewer: Viewer) {
  const ids = rows.map((r) => r['id'] as string);
  if (!ids.length) return [];

  const authorIds = [...new Set(rows.map((r) => r['user_id'] as string))];
  const [tagRows, likeRows, saveRows, jobRows, followRows] = await Promise.all([
    db('reel_hashtag_map as m')
      .join('reel_hashtags as h', 'm.hashtag_id', 'h.id')
      .whereIn('m.reel_id', ids)
      .select('m.reel_id', 'h.tag')
      .orderBy('h.tag'),
    viewer.id ? db('reel_likes').whereIn('reel_id', ids).where('user_id', viewer.id).select('reel_id') : [],
    viewer.id ? db('reel_saves').whereIn('reel_id', ids).where('user_id', viewer.id).select('reel_id') : [],
    // Why a FAILED reel failed — only ever shown to its owner or an admin.
    db('reel_processing_jobs')
      .whereIn('reel_id', ids)
      .whereNotNull('error_code')
      .select('reel_id', 'error_code', 'created_at')
      .orderBy('created_at', 'asc'),
    // Batched per author (not per reel) — one row per author the viewer already has a
    // user_follows relationship with, same pattern as users.service.ts::listFollowSide.
    viewer.id ? db('user_follows').where('follower_id', viewer.id).whereIn('following_id', authorIds).select('following_id', 'status') : [],
  ]);

  const tags = new Map<string, string[]>();
  for (const t of tagRows as Row[]) {
    const key = t['reel_id'] as string;
    tags.set(key, [...(tags.get(key) ?? []), t['tag'] as string]);
  }
  const liked = new Set((likeRows as Row[]).map((r) => r['reel_id'] as string));
  const saved = new Set((saveRows as Row[]).map((r) => r['reel_id'] as string));
  const errors = new Map<string, string>();
  for (const j of jobRows as Row[]) errors.set(j['reel_id'] as string, j['error_code'] as string);
  const followStatusByAuthor = new Map<string, 'PENDING' | 'ACCEPTED'>();
  for (const f of followRows as Row[]) followStatusByAuthor.set(f['following_id'] as string, f['status'] as 'PENDING' | 'ACCEPTED');

  return rows.map((row) => {
    const id = row['id'] as string;
    return formatReel(
      row,
      {
        hashtags: tags.get(id) ?? [],
        isLiked: liked.has(id),
        isSaved: saved.has(id),
        processingError: row['status'] === 'FAILED' ? (errors.get(id) ?? null) : null,
        followStatus: followStatusByAuthor.get(row['user_id'] as string) ?? 'NONE',
      },
      viewer,
    );
  });
}

async function loadRow(reelId: string, includeDeleted = false): Promise<Row> {
  if (!UUID.test(reelId)) throw NOT_FOUND();
  const row = (await reelQuery().where('r.id', reelId).first()) as Row | undefined;
  if (!row || (row['deleted_at'] && !includeDeleted)) throw NOT_FOUND();
  return row;
}

/**
 * Loads a reel the viewer is allowed to see. Anything they are not — private,
 * unapproved, hidden, deleted, or by someone they blocked — answers the same
 * 404 as a reel that does not exist, so its existence does not leak.
 */
async function loadViewableRow(reelId: string, viewer: Viewer): Promise<Row> {
  const row = await loadRow(reelId, viewer.isAdmin);
  if (viewer.isAdmin || (viewer.id && row['user_id'] === viewer.id)) return row;
  if (!isPubliclyVisibleRow(row)) throw NOT_FOUND();

  const author = (await db('users').where({ id: row['user_id'] }).select('is_blocked', 'is_active').first()) as
    | { is_blocked: boolean; is_active: boolean }
    | undefined;
  if (!author || author.is_blocked || author.is_active === false) throw NOT_FOUND();

  if (viewer.id) {
    const blocked = await db('user_blocks').where({ blocker_id: viewer.id, blocked_id: row['user_id'] }).first();
    if (blocked) throw NOT_FOUND();
  }
  return row;
}

async function formatOne(reelId: string, viewer: Viewer) {
  const row = await loadRow(reelId, viewer.isAdmin);
  const [formatted] = await hydrate([row], viewer);
  return formatted;
}

export async function findOne(reelId: string, viewer: Viewer) {
  const row = await loadViewableRow(reelId, viewer);
  const [formatted] = await hydrate([row], viewer);
  return formatted;
}

/** Resolves the file to serve for GET /:id/media|cover (token already verified). */
export async function getMediaFile(reelId: string, kind: 'video' | 'cover'): Promise<ObjectRef> {
  if (!UUID.test(reelId)) throw NOT_FOUND();
  const row = (await db('reels').where({ id: reelId }).first()) as Row | undefined;
  const file = row?.[kind === 'video' ? 'video_file' : 'cover_file'];
  if (!row || !isSafeReelFile(file)) throw NOT_FOUND();
  return mediaRef(file, !!row['is_public_media']);
}

// ---------------------------------------------------------------------------
// Media placement
// ---------------------------------------------------------------------------

/**
 * Puts a reel's files where its current state says they belong: in the public
 * folder only while it is APPROVED + PUBLIC + not deleted, otherwise private.
 */
export async function syncMediaLocation(reelId: string): Promise<void> {
  const row = (await db('reels').where({ id: reelId }).first()) as Row | undefined;
  if (!row || !isSafeReelFile(row['video_file'])) return;

  const shouldBePublic = isPubliclyVisibleRow(row);
  if (shouldBePublic === !!row['is_public_media']) return;

  const files = [row['video_file'] as string, row['cover_file'] as string | null];
  if (shouldBePublic) {
    // Publish the files first, then advertise the public URL.
    await moveReelMedia(files, true);
    await db('reels').where({ id: reelId }).update({ is_public_media: true });
  } else {
    // Stop advertising the public URL first, then take the files away.
    await db('reels').where({ id: reelId }).update({ is_public_media: false });
    await moveReelMedia(files, false);
  }
}

// ---------------------------------------------------------------------------
// Hashtags + categories
// ---------------------------------------------------------------------------

async function setHashtags(trx: Knex.Transaction, reelId: string, tags: string[]): Promise<void> {
  const byNormalized = new Map<string, string>();
  for (const tag of tags) {
    const normalized = tag.toLowerCase();
    if (!byNormalized.has(normalized)) byNormalized.set(normalized, tag);
  }

  await trx('reel_hashtag_map').where({ reel_id: reelId }).delete();
  if (!byNormalized.size) return;

  await trx('reel_hashtags')
    .insert([...byNormalized].map(([normalized_tag, tag]) => ({ tag, normalized_tag })))
    .onConflict('normalized_tag')
    .ignore();

  const rows = (await trx('reel_hashtags').whereIn('normalized_tag', [...byNormalized.keys()]).select('id')) as Row[];
  await trx('reel_hashtag_map').insert(rows.map((h) => ({ reel_id: reelId, hashtag_id: h['id'] })));
}

async function currentHashtags(reelId: string): Promise<string[]> {
  const rows = (await db('reel_hashtag_map as m')
    .join('reel_hashtags as h', 'm.hashtag_id', 'h.id')
    .where('m.reel_id', reelId)
    .select('h.normalized_tag')) as Row[];
  return rows.map((r) => r['normalized_tag'] as string).sort();
}

function formatCategory(row: Row) {
  return {
    id: row['id'],
    name: row['name'],
    slug: row['slug'],
    isActive: row['is_active'],
    sortOrder: row['sort_order'],
    reelCount: row['reel_count'] !== undefined ? Number(row['reel_count']) : undefined,
  };
}

export async function listCategories(includeInactive = false) {
  const query = db('reel_categories as c')
    .select('c.*')
    .select(
      db('reels as r')
        .join('users as u', 'r.user_id', 'u.id')
        .whereRaw('r.category_id = c.id')
        .where('r.status', 'APPROVED')
        .where('r.visibility', 'PUBLIC')
        .whereNull('r.deleted_at')
        .where('u.is_blocked', false)
        .where('u.is_active', true)
        .count('*')
        .as('reel_count'),
    )
    .orderBy([{ column: 'c.sort_order' }, { column: 'c.name' }]);
  if (!includeInactive) query.where('c.is_active', true);
  return ((await query) as Row[]).map(formatCategory);
}

async function assertUsableCategory(categoryId: number): Promise<void> {
  const category = await db('reel_categories').where({ id: categoryId, is_active: true }).first();
  if (!category) throw new AppError(400, 'Category not found', 'REEL_CATEGORY_NOT_FOUND');
}

function slugify(name: string): string {
  return name
    .toLowerCase()
    .normalize('NFKD')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 80);
}

export async function createCategory(data: CreateReelCategoryDtoType, adminId: string) {
  const slug = data.slug ?? slugify(data.name);
  if (!slug) throw new AppError(400, 'Please provide a slug for this category', 'REEL_CATEGORY_SLUG_REQUIRED');
  if (await db('reel_categories').where({ slug }).first()) {
    throw new AppError(409, 'A category with this slug already exists', 'REEL_CATEGORY_EXISTS');
  }

  const [{ max }] = (await db('reel_categories').max({ max: 'sort_order' })) as Array<{ max: number | null }>;
  const [row] = await db('reel_categories')
    .insert({
      name: data.name,
      slug,
      is_active: data.isActive ?? true,
      sort_order: data.sortOrder ?? Number(max ?? 0) + 1,
    })
    .returning('*');

  await logAudit(adminId, 'REEL_CATEGORY_CREATED', { name: data.name, slug }, 'reel_categories', String((row as Row)['id']));
  return formatCategory(row as Row);
}

export async function updateCategory(categoryId: number, data: UpdateReelCategoryDtoType, adminId: string) {
  const existing = await db('reel_categories').where({ id: categoryId }).first();
  if (!existing) throw new AppError(404, 'Category not found', 'REEL_CATEGORY_NOT_FOUND');

  if (data.slug && data.slug !== existing.slug && (await db('reel_categories').where({ slug: data.slug }).first())) {
    throw new AppError(409, 'A category with this slug already exists', 'REEL_CATEGORY_EXISTS');
  }

  const update: Row = { updated_at: db.fn.now() };
  if (data.name !== undefined) update['name'] = data.name;
  if (data.slug !== undefined) update['slug'] = data.slug;
  if (data.isActive !== undefined) update['is_active'] = data.isActive;
  if (data.sortOrder !== undefined) update['sort_order'] = data.sortOrder;

  const [row] = await db('reel_categories').where({ id: categoryId }).update(update).returning('*');
  await logAudit(adminId, 'REEL_CATEGORY_UPDATED', { fields: Object.keys(data) }, 'reel_categories', String(categoryId));
  return formatCategory(row as Row);
}

// ---------------------------------------------------------------------------
// Upload → processing
// ---------------------------------------------------------------------------

function assertPublishingEnabled(isAdmin: boolean): void {
  if (!env.REELS_PUBLISHING_ENABLED && !isAdmin) {
    throw new AppError(503, 'Publishing new reels is temporarily unavailable', 'REELS_PUBLISHING_DISABLED');
  }
}

/** Throws the errors that should reject an upload before its file is even parsed. */
export async function assertCanUpload(userId: string, isAdmin: boolean): Promise<void> {
  assertPublishingEnabled(isAdmin);
  if (!ffmpegAvailable) {
    throw new AppError(503, 'Video processing is not available on this server', 'REELS_PROCESSING_UNAVAILABLE');
  }
  if (isAdmin) return;

  const [{ total }] = await db('reels')
    .where({ user_id: userId })
    .where('created_at', '>', db.raw("now() - interval '24 hours'"))
    .count({ total: '*' });
  if (Number(total) >= env.REEL_DAILY_UPLOAD_LIMIT) {
    throw new AppError(429, 'You have reached today\'s reel upload limit', 'REEL_DAILY_LIMIT');
  }
}

/**
 * Registers an uploaded source file and queues it for processing. The reel
 * starts life as PROCESSING; the worker turns it into a DRAFT and then,
 * because `publish_when_ready` is always set here, immediately publishes it
 * (PENDING for a member's public reel, APPROVED otherwise) — there is no
 * draft resting state for a new upload.
 */
export async function createFromUpload(
  userId: string,
  sourceFile: string,
  sizeBytes: number,
  edit: UploadReelDtoType,
  onQueued: () => void,
) {
  if (edit.categoryId) await assertUsableCategory(edit.categoryId);
  const track = edit.trackId ? await getUsableTrack(edit.trackId) : null;
  const reelId = await db.transaction(async (trx) => {
    const [reel] = await trx('reels')
      .insert({
        user_id: userId,
        status: 'PROCESSING',
        visibility: edit.visibility,
        caption: edit.caption ?? '',
        category_id: edit.categoryId ?? null,
        location: edit.location ?? null,
        publish_when_ready: true,
        source_file: sourceFile,
        size_bytes: sizeBytes,
        is_muted: edit.muted && !track,
        track_id: track ? track['id'] : null,
        track_title: track ? track['title'] : null,
        track_artist: track ? track['artist'] : null,
        track_credit: track ? track['credit'] ?? null : null,
        track_start_ms: track ? edit.trackStartMs : 0,
        original_volume: edit.originalVolume,
        music_volume: edit.musicVolume,
        cover_focus_x: edit.coverFocusX,
        cover_focus_y: edit.coverFocusY,
      })
      .returning('id');
    const id = (reel as Row)['id'] as string;
    if (edit.hashtags?.length) await setHashtags(trx, id, edit.hashtags);
    await trx('reel_processing_jobs').insert({
      reel_id: id,
      params: JSON.stringify({
        trimStartMs: edit.trimStartMs,
        trimEndMs: edit.trimEndMs ?? null,
        muted: edit.muted,
        coverTimeMs: edit.coverTimeMs ?? null,
        trackId: track ? track['id'] : null,
        trackStartMs: edit.trackStartMs,
        originalVolume: edit.originalVolume,
        musicVolume: edit.musicVolume,
      }),
    });
    return id;
  });

  await logAudit(userId, 'REEL_UPLOADED', { sizeBytes }, 'reels', reelId);
  onQueued();
  return formatOne(reelId, { id: userId, isAdmin: false });
}

/** Re-queues a FAILED reel whose source file is still on disk. */
export async function retryProcessing(reelId: string, viewer: Viewer, onQueued: () => void) {
  const row = await loadRow(reelId);
  if (!viewer.isAdmin && row['user_id'] !== viewer.id) throw NOT_FOUND();
  if (row['status'] !== 'FAILED') throw new AppError(409, 'This reel is not in a failed state', 'REEL_NOT_FAILED');
  if (!isSafeReelFile(row['source_file'])) {
    throw new AppError(409, 'The original video is no longer available — please upload it again', 'REEL_SOURCE_GONE');
  }

  const lastJob = (await db('reel_processing_jobs')
    .where({ reel_id: reelId })
    .orderBy('created_at', 'desc')
    .first()) as Row | undefined;

  await db.transaction(async (trx) => {
    await trx('reels').where({ id: reelId }).update({ status: 'PROCESSING', updated_at: trx.fn.now() });
    await trx('reel_processing_jobs').insert({
      reel_id: reelId,
      params: JSON.stringify(lastJob?.['params'] ?? {}),
    });
  });

  onQueued();
  return formatOne(reelId, viewer);
}

// ---------------------------------------------------------------------------
// Publishing + editing
// ---------------------------------------------------------------------------

async function notifyAdminsOfPendingReel(reelId: string, authorId: string): Promise<void> {
  const [admins, author] = await Promise.all([
    db('users').whereIn('role', ['ADMIN', 'SUPER_ADMIN']).select('id'),
    db('users').where({ id: authorId }).select('display_name', 'user_name').first(),
  ]);
  const name = (author as Row | undefined)?.['display_name'] || (author as Row | undefined)?.['user_name'] || 'A member';
  await Promise.all(
    (admins as Row[]).map((admin) =>
      notificationsService.create(admin['id'] as string, 'REEL_PENDING', `New reel from ${name} is pending approval.`, reelId),
    ),
  );
}

/**
 * Moves a processed reel out of DRAFT/REJECTED. Private reels and reels by an
 * admin go straight to APPROVED; a member's public reel waits for review.
 */
async function applyPublish(row: Row, authorIsAdmin: boolean): Promise<'APPROVED' | 'PENDING'> {
  const reelId = row['id'] as string;
  const status = authorIsAdmin || row['visibility'] === 'PRIVATE' ? 'APPROVED' : 'PENDING';

  await db('reels')
    .where({ id: reelId })
    .update({
      status,
      publish_when_ready: false,
      rejection_reason: null,
      published_at: status === 'APPROVED' ? db.raw("COALESCE(published_at, date_trunc('milliseconds', now()))") : row['published_at'] ?? null,
      updated_at: db.fn.now(),
    });

  await syncMediaLocation(reelId);
  if (status === 'PENDING') await notifyAdminsOfPendingReel(reelId, row['user_id'] as string);
  await logAudit(row['user_id'] as string, 'REEL_PUBLISHED', { status, visibility: row['visibility'] }, 'reels', reelId);
  return status;
}

export async function publish(reelId: string, viewer: Viewer) {
  const row = await loadRow(reelId);
  if (row['user_id'] !== viewer.id) throw NOT_FOUND();
  assertPublishingEnabled(viewer.isAdmin);

  switch (row['status']) {
    case 'PROCESSING':
      // Remember the intent; the worker publishes it the moment it is ready.
      await db('reels').where({ id: reelId }).update({ publish_when_ready: true, updated_at: db.fn.now() });
      break;
    case 'DRAFT':
    case 'REJECTED':
      if (row['visibility'] === 'PUBLIC' && !row['category_id']) {
        throw new AppError(400, 'A category is required for public reels', 'REEL_CATEGORY_REQUIRED');
      }
      await applyPublish(row, viewer.isAdmin);
      break;
    case 'FAILED':
      throw new AppError(409, 'This video could not be processed — retry or upload it again', 'REEL_NOT_READY');
    default:
      throw new AppError(409, 'This reel has already been published', 'REEL_ALREADY_PUBLISHED');
  }
  return formatOne(reelId, viewer);
}

/** Called by the worker when processing finishes on a reel the owner already asked to publish. */
export async function publishWhenReady(reelId: string): Promise<void> {
  const row = (await db('reels').where({ id: reelId }).first()) as Row | undefined;
  if (!row || row['deleted_at'] || row['status'] !== 'DRAFT' || !row['publish_when_ready']) return;
  const author = (await db('users').where({ id: row['user_id'] }).select('role').first()) as { role?: string } | undefined;
  const authorIsAdmin = isAdminRole(author?.role);
  if (!env.REELS_PUBLISHING_ENABLED && !authorIsAdmin) return;
  await applyPublish(row, authorIsAdmin);
}

export async function update(reelId: string, viewer: Viewer, data: UpdateReelDtoType) {
  const row = await loadRow(reelId);
  const isOwner = row['user_id'] === viewer.id;
  if (!isOwner && !viewer.isAdmin) throw NOT_FOUND();

  if (data.categoryId) await assertUsableCategory(data.categoryId);

  const nextVisibilityForCategoryCheck = data.visibility ?? (row['visibility'] as string);
  const nextCategoryId = data.categoryId !== undefined ? data.categoryId : row['category_id'];
  if (nextVisibilityForCategoryCheck === 'PUBLIC' && !nextCategoryId) {
    throw new AppError(400, 'A category is required for public reels', 'REEL_CATEGORY_REQUIRED');
  }

  const fields: Row = {};
  if (data.caption !== undefined) fields['caption'] = data.caption;
  if (data.categoryId !== undefined) fields['category_id'] = data.categoryId;
  if (data.location !== undefined) fields['location'] = data.location;
  if (data.visibility !== undefined) fields['visibility'] = data.visibility;

  let hashtagsChanged = false;
  if (data.hashtags !== undefined) {
    const next = [...new Set(data.hashtags.map((t) => t.toLowerCase()))].sort();
    hashtagsChanged = JSON.stringify(next) !== JSON.stringify(await currentHashtags(reelId));
  }

  const moderatedChange =
    hashtagsChanged ||
    contentChanged(data as Row, row, { caption: 'caption', categoryId: 'category_id', location: 'location' });
  const nextVisibility = data.visibility ?? (row['visibility'] as string);
  const visibilityChanged = nextVisibility !== row['visibility'];

  // Re-moderation, mirroring posts/business/jobs/events: what an admin has
  // approved is the content they saw. A member changing it (or exposing a
  // private reel to everyone) sends a PUBLIC reel back to the queue. Private
  // reels are only ever seen by their owner, so they need no review.
  let nextStatus = row['status'] as string;
  if (!viewer.isAdmin) {
    if (row['status'] === 'APPROVED' && nextVisibility === 'PUBLIC' && (visibilityChanged || moderatedChange)) {
      nextStatus = 'PENDING';
    } else if (row['status'] === 'PENDING' && nextVisibility === 'PRIVATE') {
      nextStatus = 'APPROVED';
    } else if (row['status'] === 'REJECTED' && (moderatedChange || visibilityChanged)) {
      nextStatus = nextVisibility === 'PUBLIC' ? 'PENDING' : 'APPROVED';
    }
    if (nextStatus === 'PENDING' && row['status'] !== 'PENDING') assertPublishingEnabled(false);
  }

  if (nextStatus !== row['status']) {
    fields['status'] = nextStatus;
    if (nextStatus !== 'REJECTED') fields['rejection_reason'] = null;
    if (nextStatus === 'APPROVED' && !row['published_at']) fields['published_at'] = NOW_MS();
  }

  await db.transaction(async (trx) => {
    if (Object.keys(fields).length) {
      await trx('reels').where({ id: reelId }).update({ ...fields, updated_at: trx.fn.now() });
    }
    if (data.hashtags !== undefined && hashtagsChanged) await setHashtags(trx, reelId, data.hashtags);
  });

  await syncMediaLocation(reelId);
  if (nextStatus === 'PENDING' && row['status'] !== 'PENDING') {
    await notifyAdminsOfPendingReel(reelId, row['user_id'] as string);
  }
  await logAudit(
    viewer.id ?? null,
    'REEL_UPDATED',
    { byAdmin: !isOwner, fields: Object.keys(data), status: nextStatus },
    'reels',
    reelId,
  );

  return formatOne(reelId, viewer);
}

/**
 * Soft delete: the row stays for audit/recovery, the files go private at once
 * and are removed from disk by the worker's sweep after the retention period.
 */
export async function remove(reelId: string, viewer: Viewer, reason?: string) {
  const row = await loadRow(reelId);
  const isOwner = row['user_id'] === viewer.id;
  if (!isOwner && !viewer.isAdmin) throw NOT_FOUND();
  if (!isOwner && (!reason || reason.trim().length < 3)) {
    throw new AppError(400, 'A reason is required', 'REEL_REMOVAL_REASON_REQUIRED');
  }

  await db('reels')
    .where({ id: reelId })
    .update({ deleted_at: db.fn.now(), publish_when_ready: false, is_featured: false, updated_at: db.fn.now() });
  await db('reel_processing_jobs').where({ reel_id: reelId, status: 'QUEUED' }).update({ status: 'FAILED', error_code: 'REEL_DELETED' });
  await syncMediaLocation(reelId);
  deleteReelSource(row['source_file']);

  if (!isOwner) {
    await notificationsService.create(
      row['user_id'] as string,
      'REEL_REMOVED',
      reason ? `Your reel was removed by an admin: ${reason}` : 'Your reel was removed by an admin.',
      reelId,
      undefined,
      reason ? { reason } : {},
    );
  }
  await logAudit(viewer.id ?? null, isOwner ? 'REEL_DELETED' : 'REEL_REMOVED_BY_ADMIN', { reason: reason ?? null }, 'reels', reelId);
  if (!isOwner) {
    await reportsService.resolvePendingReportsForTarget('REEL', reelId, viewer.id as string, 'Reel removed by admin');
  }
  return { message: 'Reel deleted successfully' };
}

// ---------------------------------------------------------------------------
// Feeds, explore, search
// ---------------------------------------------------------------------------

interface Page<T> {
  data: T[];
  nextCursor: string | null;
}

function keysetCursorFor(row: Row | undefined, column: string): string | null {
  if (!row) return null;
  return encodeCursor({ t: (row[column] as Date).toISOString(), id: row['id'] });
}

async function latestPage(
  viewer: Viewer,
  limit: number,
  cursor: string | undefined,
  filter: (qb: Knex.QueryBuilder) => void,
): Promise<Page<Awaited<ReturnType<typeof hydrate>>[number]>> {
  const after = readKeysetCursor(cursor);
  const query = reelQuery()
    .modify((qb) => wherePubliclyVisible(qb, viewer.id))
    .modify(filter);
  if (after) query.whereRaw('(r.published_at, r.id) < (?, ?)', [after.t, after.id]);

  const rows = (await query
    .orderBy([
      { column: 'r.published_at', order: 'desc' },
      { column: 'r.id', order: 'desc' },
    ])
    .limit(limit + 1)) as Row[];

  const page = rows.slice(0, limit);
  return {
    data: await hydrate(page, viewer),
    nextCursor: rows.length > limit ? keysetCursorFor(page[page.length - 1], 'published_at') : null,
  };
}

const TRENDING_SCORE = `(
  r.view_count * ${TRENDING_WEIGHTS.view} + r.completed_count * ${TRENDING_WEIGHTS.completed}
  + r.like_count * ${TRENDING_WEIGHTS.like} + r.comment_count * ${TRENDING_WEIGHTS.comment}
  + r.save_count * ${TRENDING_WEIGHTS.save} + r.share_count * ${TRENDING_WEIGHTS.share}
) / power(extract(epoch from (now() - r.published_at)) / 3600 + 2, ${TRENDING_GRAVITY})`;

async function trendingRows(viewer: Viewer, limit: number, offset: number, categoryId?: number, windowed = true): Promise<Row[]> {
  const query = reelQuery()
    .select(db.raw(`${TRENDING_SCORE} as score`))
    .modify((qb) => wherePubliclyVisible(qb, viewer.id));
  if (categoryId) query.where('r.category_id', categoryId);
  if (windowed) query.where('r.published_at', '>', db.raw(`now() - interval '${TRENDING_WINDOW_DAYS} days'`));

  return (await query
    .orderByRaw('score desc, r.published_at desc, r.id desc')
    .limit(limit + 1)
    .offset(offset)) as Row[];
}

async function trendingPage(viewer: Viewer, limit: number, cursor: string | undefined, categoryId?: number) {
  const decoded = decodeCursor(cursor);
  const { offset, snapshot } = readOffsetCursor(cursor);
  // A quiet community may have nothing inside the window; rather than show an
  // empty Trending tab, fall back to all-time. The choice is pinned in the
  // cursor so later pages keep paging the same list.
  let windowed = decoded ? decoded['w'] !== false : true;
  let rows = await trendingRows(viewer, limit, offset, categoryId, windowed);
  if (!decoded && rows.length === 0) {
    windowed = false;
    rows = await trendingRows(viewer, limit, offset, categoryId, windowed);
  }

  const page = rows.slice(0, limit);
  return {
    data: await hydrate(page, viewer),
    nextCursor: rows.length > limit ? encodeCursor({ o: offset + limit, s: snapshot.toISOString(), w: windowed }) : null,
  };
}

/**
 * "For You": a transparent weighted score (see FOR_YOU_WEIGHTS) rather than a
 * follower graph, since there is no follow system.
 *
 *  - every rate is smoothed with a prior so one lucky early view cannot win;
 *  - reels the viewer already watched recently sink to the back instead of
 *    disappearing (a small catalogue must not produce an empty feed);
 *  - no creator gets more than FOR_YOU_PER_CREATOR reels before everyone
 *    else's are shown.
 *
 * "Seen" is frozen at the moment the first page was requested (the cursor's
 * snapshot), so watching reels mid-session does not reshuffle later pages.
 */
async function forYouPage(viewer: Viewer, limit: number, cursor: string | undefined, categoryId?: number) {
  const { offset, snapshot } = readOffsetCursor(cursor);
  const w = FOR_YOU_WEIGHTS;

  const affinity = viewer.id
    ? db.raw(
        `CASE WHEN r.category_id IN (
           SELECT r2.category_id FROM reel_likes l JOIN reels r2 ON r2.id = l.reel_id
           WHERE l.user_id = ? AND r2.category_id IS NOT NULL
         ) THEN 1 ELSE 0 END`,
        [viewer.id],
      )
    : db.raw('0');

  const seen = viewer.id
    ? db.raw(
        `EXISTS (
           SELECT 1 FROM reel_views v
           WHERE v.reel_id = r.id AND v.user_id = ?
             AND v.created_at <= ? AND v.created_at > ?::timestamptz - interval '${REEL_SEEN_WINDOW_DAYS} days'
         )`,
        [viewer.id, snapshot, snapshot],
      )
    : db.raw('false');

  const score = db.raw(
    `(
       ${w.completion} * ((r.completed_count + ${FOR_YOU_PRIOR_HITS})::float / (r.view_count + ${FOR_YOU_PRIOR_VIEWS}))
     + ${w.watchTime} * LEAST(1, (r.watch_ms_total + ${FOR_YOU_PRIOR_HITS} * 0.5 * GREATEST(COALESCE(r.duration_ms, 1), 1))::float
                                 / ((r.view_count + ${FOR_YOU_PRIOR_VIEWS}) * GREATEST(COALESCE(r.duration_ms, 1), 1)))
     + ${w.likes} * LEAST(1, (r.like_count + ${FOR_YOU_PRIOR_HITS})::float / (r.view_count + ${FOR_YOU_PRIOR_VIEWS}))
     + ${w.comments} * LEAST(1, (r.comment_count * 2 + ${FOR_YOU_PRIOR_HITS})::float / (r.view_count + ${FOR_YOU_PRIOR_VIEWS}))
     + ${w.freshness} * exp(-(extract(epoch from (now() - r.published_at)) / 3600) / ${FOR_YOU_FRESHNESS_HOURS})
     + ${w.categoryAffinity} * (?)
     + CASE WHEN r.is_featured THEN ${FOR_YOU_FEATURED_BOOST} ELSE 0 END
     )`,
    [affinity],
  );

  const inner = reelQuery()
    .select({ score, seen })
    .modify((qb) => wherePubliclyVisible(qb, viewer.id));
  if (categoryId) inner.where('r.category_id', categoryId);

  const ranked = db
    .select('x.*')
    .select(db.raw('row_number() OVER (PARTITION BY x.user_id ORDER BY x.score DESC, x.id DESC) AS creator_rank'))
    .from(inner.as('x'));

  const rows = (await db
    .select('*')
    .from(ranked.as('y'))
    .orderByRaw(`y.seen ASC, floor((y.creator_rank - 1) / ${FOR_YOU_PER_CREATOR}) ASC, y.score DESC, y.published_at DESC, y.id DESC`)
    .limit(limit + 1)
    .offset(offset)) as Row[];

  const page = rows.slice(0, limit);
  return {
    data: await hydrate(page, viewer),
    nextCursor: rows.length > limit ? encodeCursor({ o: offset + limit, s: snapshot.toISOString() }) : null,
  };
}

export async function feed(query: FeedQueryDtoType, viewer: Viewer) {
  const { tab, categoryId, cursor, limit } = query;
  if (tab === 'latest') {
    return latestPage(viewer, limit, cursor, (qb) => {
      if (categoryId) qb.where('r.category_id', categoryId);
    });
  }
  if (tab === 'trending') return trendingPage(viewer, limit, cursor, categoryId);
  return forYouPage(viewer, limit, cursor, categoryId);
}

/** Captions and hashtags; never returns private, unapproved, hidden or deleted reels. */
export async function search(query: SearchReelsQueryDtoType, viewer: Viewer) {
  const { q, hashtag, categoryId, userId, cursor, limit } = query;
  const term = q?.replace(/^#+/, '');

  return latestPage(viewer, limit, cursor, (qb) => {
    if (categoryId) qb.where('r.category_id', categoryId);
    if (userId) qb.where('r.user_id', userId);
    if (hashtag) {
      qb.whereExists(
        db('reel_hashtag_map as m')
          .join('reel_hashtags as h', 'm.hashtag_id', 'h.id')
          .whereRaw('m.reel_id = r.id')
          .where('h.normalized_tag', hashtag.toLowerCase())
          .select(db.raw('1')),
      );
    }
    if (term) {
      const like = `%${escapeLike(term)}%`;
      qb.where(function () {
        this.whereILike('r.caption', like).orWhereExists(
          db('reel_hashtag_map as m')
            .join('reel_hashtags as h', 'm.hashtag_id', 'h.id')
            .whereRaw('m.reel_id = r.id')
            .whereILike('h.normalized_tag', like)
            .select(db.raw('1')),
        );
      });
    }
  });
}

export async function explore(viewer: Viewer) {
  const [categories, trending, featuredRows, hashtagRows] = await Promise.all([
    listCategories(),
    trendingPage(viewer, 12, undefined),
    reelQuery()
      .modify((qb) => wherePubliclyVisible(qb, viewer.id))
      .where('r.is_featured', true)
      .orderBy('r.published_at', 'desc')
      .limit(10) as Promise<Row[]>,
    db('reel_hashtag_map as m')
      .join('reel_hashtags as h', 'm.hashtag_id', 'h.id')
      .join('reels as r', 'm.reel_id', 'r.id')
      .join('users as u', 'r.user_id', 'u.id')
      .modify((qb) => wherePubliclyVisible(qb, viewer.id))
      .groupBy('h.id', 'h.tag')
      .select('h.tag')
      .count({ total: '*' })
      .orderBy('total', 'desc')
      .limit(15) as Promise<Row[]>,
  ]);

  return {
    categories,
    trending: trending.data,
    featured: await hydrate(featuredRows, viewer),
    hashtags: hashtagRows.map((h) => ({ tag: h['tag'], reelCount: Number(h['total']) })),
  };
}

// ---------------------------------------------------------------------------
// My reels / saved reels
// ---------------------------------------------------------------------------

export async function findMine(userId: string, query: MyReelsQueryDtoType) {
  const { status, page, limit } = query;
  const viewer: Viewer = { id: userId, isAdmin: false };

  const base = () => {
    const qb = db('reels as r').where('r.user_id', userId).whereNull('r.deleted_at');
    if (status) qb.where('r.status', status);
    return qb;
  };

  const [rows, [{ total }], statusRows] = await Promise.all([
    reelQuery()
      .where('r.user_id', userId)
      .whereNull('r.deleted_at')
      .modify((qb) => {
        if (status) qb.where('r.status', status);
      })
      .orderBy('r.created_at', 'desc')
      .limit(limit)
      .offset((page - 1) * limit) as Promise<Row[]>,
    base().count({ total: '*' }),
    db('reels').where({ user_id: userId }).whereNull('deleted_at').groupBy('status').select('status').count({ total: '*' }),
  ]);

  // Totals for the creator's own dashboard ("basic performance metrics").
  const [totals] = (await db('reels')
    .where({ user_id: userId })
    .whereNull('deleted_at')
    .sum({ views: 'view_count', likes: 'like_count', comments: 'comment_count', saves: 'save_count', shares: 'share_count' })) as Row[];

  return {
    data: await hydrate(rows, viewer),
    total: Number(total),
    page,
    limit,
    totalPages: Math.ceil(Number(total) / limit),
    statusCounts: Object.fromEntries((statusRows as Row[]).map((s) => [s['status'] as string, Number(s['total'])])),
    totals: {
      views: Number(totals?.['views'] ?? 0),
      likes: Number(totals?.['likes'] ?? 0),
      comments: Number(totals?.['comments'] ?? 0),
      saves: Number(totals?.['saves'] ?? 0),
      shares: Number(totals?.['shares'] ?? 0),
    },
  };
}

/** A member's saved list is private to them — there is no way to read someone else's. */
export async function findSaved(userId: string, page: number, limit: number) {
  const viewer: Viewer = { id: userId, isAdmin: false };
  const scope = (qb: Knex.QueryBuilder) => {
    qb.join('reel_saves as s', 's.reel_id', 'r.id')
      .where('s.user_id', userId)
      // Still watchable: public and approved, or the member's own reel.
      .where(function () {
        this.where(function () {
          wherePubliclyVisible(this, userId);
        }).orWhere(function () {
          this.where('r.user_id', userId).whereNull('r.deleted_at');
        });
      });
  };

  const [rows, [{ total }]] = await Promise.all([
    reelQuery()
      .modify(scope)
      .orderBy('s.created_at', 'desc')
      .limit(limit)
      .offset((page - 1) * limit) as Promise<Row[]>,
    db('reels as r').join('users as u', 'r.user_id', 'u.id').modify(scope).count({ total: '*' }),
  ]);

  return {
    data: await hydrate(rows, viewer),
    total: Number(total),
    page,
    limit,
    totalPages: Math.ceil(Number(total) / limit),
  };
}

// ---------------------------------------------------------------------------
// Engagement
// ---------------------------------------------------------------------------

/** Liking, saving and commenting need a reel the viewer can actually watch. */
async function loadEngageableRow(reelId: string, viewer: Viewer): Promise<Row> {
  const row = await loadViewableRow(reelId, viewer);
  if (row['deleted_at'] || !['APPROVED', 'PENDING', 'DRAFT', 'HIDDEN', 'REJECTED'].includes(row['status'] as string)) {
    throw NOT_FOUND();
  }
  return row;
}

async function actorName(userId: string): Promise<string> {
  const actor = (await db('users').where({ id: userId }).select('display_name', 'user_name').first()) as
    | { display_name: string; user_name: string }
    | undefined;
  return actor?.display_name || actor?.user_name || 'Someone';
}

async function counter(reelId: string, column: string): Promise<number> {
  const row = (await db('reels').where({ id: reelId }).select(column).first()) as Row | undefined;
  return Number(row?.[column] ?? 0);
}

export async function like(reelId: string, viewer: Viewer) {
  const userId = viewer.id as string;
  const row = await loadEngageableRow(reelId, viewer);

  try {
    await db.transaction(async (trx) => {
      await trx('reel_likes').insert({ reel_id: reelId, user_id: userId });
      await trx('reels').where({ id: reelId }).increment('like_count', 1);
    });
  } catch (err) {
    // The unique (reel_id, user_id) constraint is what makes a double tap or a
    // concurrent duplicate request harmless.
    if ((err as { code?: string }).code === '23505') {
      throw new AppError(409, 'You have already liked this reel', 'REEL_ALREADY_LIKED');
    }
    throw err;
  }

  const ownerId = row['user_id'] as string;
  if (ownerId !== userId) {
    const name = await actorName(userId);
    await notificationsService.create(ownerId, 'NEW_REEL_LIKE', `${name} liked your reel`, reelId, {
      actorName: name,
      aggregateLabel: 'liked your reel',
    });
  }
  return { message: 'Reel liked successfully', likeCount: await counter(reelId, 'like_count') };
}

export async function unlike(reelId: string, viewer: Viewer) {
  // Undo is deliberately not gated on visibility: a member must be able to take
  // back a like on a reel that has since been hidden or made private.
  if (!UUID.test(reelId)) throw NOT_FOUND();
  await db.transaction(async (trx) => {
    const deleted = await trx('reel_likes').where({ reel_id: reelId, user_id: viewer.id }).delete();
    if (!deleted) throw new AppError(404, 'You have not liked this reel', 'REEL_NOT_LIKED');
    await trx('reels').where({ id: reelId }).update({ like_count: trx.raw('GREATEST(like_count - 1, 0)') });
  });
  return { message: 'Reel unliked successfully', likeCount: await counter(reelId, 'like_count') };
}

export async function save(reelId: string, viewer: Viewer) {
  await loadEngageableRow(reelId, viewer);
  try {
    await db.transaction(async (trx) => {
      await trx('reel_saves').insert({ reel_id: reelId, user_id: viewer.id });
      await trx('reels').where({ id: reelId }).increment('save_count', 1);
    });
  } catch (err) {
    if ((err as { code?: string }).code === '23505') {
      throw new AppError(409, 'You have already saved this reel', 'REEL_ALREADY_SAVED');
    }
    throw err;
  }
  return { message: 'Reel saved successfully' };
}

export async function unsave(reelId: string, viewer: Viewer) {
  if (!UUID.test(reelId)) throw NOT_FOUND();
  await db.transaction(async (trx) => {
    const deleted = await trx('reel_saves').where({ reel_id: reelId, user_id: viewer.id }).delete();
    if (!deleted) throw new AppError(404, 'You have not saved this reel', 'REEL_NOT_SAVED');
    await trx('reels').where({ id: reelId }).update({ save_count: trx.raw('GREATEST(save_count - 1, 0)') });
  });
  return { message: 'Reel removed from saved' };
}

function formatComment(row: Row, viewer: Viewer, reelOwnerId: string) {
  return {
    id: row['id'],
    content: row['content'],
    reelId: row['reel_id'],
    parentId: row['parent_id'] ?? null,
    createdAt: row['created_at'],
    user: {
      id: row['user_id'],
      userName: row['user_name'],
      displayName: row['display_name'],
      avatar: row['avatar'],
      isTrusted: row['is_trusted'],
    },
    canDelete: viewer.isAdmin || (!!viewer.id && (row['user_id'] === viewer.id || reelOwnerId === viewer.id)),
  };
}

export async function getComments(reelId: string, viewer: Viewer, limit: number, cursor?: string) {
  const reel = await loadViewableRow(reelId, viewer);
  const after = readKeysetCursor(cursor);

  const query = db('reel_comments as cm')
    .join('users as u', 'cm.user_id', 'u.id')
    .where('cm.reel_id', reelId)
    .whereNull('cm.deleted_at')
    .select('cm.*', 'u.user_name', 'u.display_name', 'u.avatar', 'u.is_trusted');
  if (after) query.whereRaw('(cm.created_at, cm.id) < (?, ?)', [after.t, after.id]);
  if (!viewer.isAdmin && viewer.id) {
    query.whereNotIn('cm.user_id', db('user_blocks').select('blocked_id').where('blocker_id', viewer.id));
  }

  const rows = (await query
    .orderBy([
      { column: 'cm.created_at', order: 'desc' },
      { column: 'cm.id', order: 'desc' },
    ])
    .limit(limit + 1)) as Row[];

  const page = rows.slice(0, limit);
  return {
    data: page.map((r) => formatComment(r, viewer, reel['user_id'] as string)),
    nextCursor: rows.length > limit ? keysetCursorFor(page[page.length - 1], 'created_at') : null,
    total: Number(reel['comment_count']),
  };
}

export async function addComment(reelId: string, viewer: Viewer, content: string) {
  const userId = viewer.id as string;
  const reel = await loadEngageableRow(reelId, viewer);

  const commentId = await db.transaction(async (trx) => {
    const [comment] = await trx('reel_comments')
      .insert({ reel_id: reelId, user_id: userId, content, created_at: NOW_MS(), updated_at: NOW_MS() })
      .returning('id');
    await trx('reels').where({ id: reelId }).increment('comment_count', 1);
    return (comment as Row)['id'] as string;
  });

  const ownerId = reel['user_id'] as string;
  if (ownerId !== userId) {
    const name = await actorName(userId);
    await notificationsService.create(ownerId, 'NEW_REEL_COMMENT', `${name} commented on your reel`, reelId, {
      actorName: name,
      aggregateLabel: 'commented on your reel',
    });
  }

  const row = (await db('reel_comments as cm')
    .join('users as u', 'cm.user_id', 'u.id')
    .where('cm.id', commentId)
    .select('cm.*', 'u.user_name', 'u.display_name', 'u.avatar', 'u.is_trusted')
    .first()) as Row;
  return { ...formatComment(row, viewer, ownerId), commentCount: await counter(reelId, 'comment_count') };
}

/** The comment's author, the reel's owner, or an admin may remove a comment. */
export async function deleteComment(commentId: string, viewer: Viewer) {
  const missing = () => new AppError(404, 'Comment not found', 'REEL_COMMENT_NOT_FOUND');
  if (!UUID.test(commentId)) throw missing();

  const comment = (await db('reel_comments as cm')
    .join('reels as r', 'cm.reel_id', 'r.id')
    .where('cm.id', commentId)
    .whereNull('cm.deleted_at')
    .select('cm.*', 'r.user_id as reel_owner_id')
    .first()) as Row | undefined;
  if (!comment) throw missing();

  const isAuthor = comment['user_id'] === viewer.id;
  const isReelOwner = comment['reel_owner_id'] === viewer.id;
  if (!isAuthor && !isReelOwner && !viewer.isAdmin) throw missing();

  await db.transaction(async (trx) => {
    const updated = await trx('reel_comments').where({ id: commentId }).whereNull('deleted_at').update({ deleted_at: trx.fn.now() });
    if (updated) {
      await trx('reels').where({ id: comment['reel_id'] }).update({ comment_count: trx.raw('GREATEST(comment_count - 1, 0)') });
    }
  });

  if (!isAuthor) {
    await logAudit(viewer.id ?? null, 'REEL_COMMENT_REMOVED', { byAdmin: viewer.isAdmin && !isReelOwner }, 'reel_comments', commentId);
  }
  return {
    message: 'Comment deleted successfully',
    commentCount: await counter(comment['reel_id'] as string, 'comment_count'),
  };
}

/**
 * Records watch data. Every call adds to the reel's watch-time totals, but the
 * public view counter only moves for a *qualified* view — long enough to count,
 * and not a repeat by the same viewer within the dedupe window — so reloading
 * or looping a reel cannot inflate it.
 */
export async function recordView(reelId: string, viewer: Viewer, data: RecordViewDtoType) {
  const row = await loadViewableRow(reelId, viewer);
  if (!isPubliclyVisibleRow(row)) return { counted: false };
  // A creator watching their own reel is not an audience.
  if (viewer.id && row['user_id'] === viewer.id) return { counted: false };

  const identity: Row | null = viewer.id
    ? { user_id: viewer.id }
    : data.sessionId
      ? { session_id: data.sessionId }
      : null;
  if (!identity) return { counted: false };

  const duration = Number(row['duration_ms'] ?? 0);
  const watchMs = duration > 0 ? Math.min(data.watchMs, duration) : data.watchMs;
  const qualified = data.completed || watchMs >= Math.min(REEL_VIEW_MIN_WATCH_MS, duration || REEL_VIEW_MIN_WATCH_MS);
  if (!qualified) return { counted: false };

  const counted = await db.transaction(async (trx) => {
    const recent = (await trx('reel_views')
      .where({ reel_id: reelId, ...identity })
      .where('created_at', '>', trx.raw(`now() - interval '${REEL_VIEW_DEDUPE_HOURS} hours'`))
      .orderBy('created_at', 'desc')
      .first()) as Row | undefined;

    if (recent) {
      // Same viewer again: keep their best watch, never a second view.
      const extraWatch = Math.max(0, watchMs - Number(recent['watch_ms']));
      const newlyCompleted = data.completed && !recent['completed'];
      if (extraWatch || newlyCompleted) {
        await trx('reel_views')
          .where({ id: recent['id'] })
          .update({ watch_ms: Math.max(watchMs, Number(recent['watch_ms'])), completed: !!recent['completed'] || data.completed });
        await trx('reels')
          .where({ id: reelId })
          .update({
            watch_ms_total: trx.raw('watch_ms_total + ?', [extraWatch]),
            completed_count: trx.raw('completed_count + ?', [newlyCompleted ? 1 : 0]),
          });
      }
      return false;
    }

    await trx('reel_views').insert({ reel_id: reelId, ...identity, watch_ms: watchMs, completed: data.completed });
    await trx('reels')
      .where({ id: reelId })
      .update({
        view_count: trx.raw('view_count + 1'),
        watch_ms_total: trx.raw('watch_ms_total + ?', [watchMs]),
        completed_count: trx.raw('completed_count + ?', [data.completed ? 1 : 0]),
      });
    return true;
  });

  return { counted };
}

export async function recordShare(reelId: string, viewer: Viewer) {
  const row = await loadViewableRow(reelId, viewer);
  if (!isPubliclyVisibleRow(row)) throw new AppError(409, 'Only published public reels can be shared', 'REEL_NOT_SHAREABLE');
  await db('reels').where({ id: reelId }).increment('share_count', 1);
  return { shareCount: await counter(reelId, 'share_count') };
}

// ---------------------------------------------------------------------------
// Admin / moderation
// ---------------------------------------------------------------------------

export async function countPending() {
  const [{ count }] = await db('reels').where({ status: 'PENDING' }).whereNull('deleted_at').count({ count: '*' });
  return { count: Number(count) };
}

const ADMIN_VIEWER = (adminId: string): Viewer => ({ id: adminId, isAdmin: true });

export async function adminList(query: AdminListReelsQueryDtoType, adminId: string) {
  const { id, status, visibility, categoryId, userId, search: term, featured, reported, includeDeleted, dateFrom, dateTo, page, limit } = query;

  const scope = (qb: Knex.QueryBuilder) => {
    if (!includeDeleted) qb.whereNull('r.deleted_at');
    if (id) qb.where('r.id', id);
    if (status) qb.where('r.status', status);
    if (visibility) qb.where('r.visibility', visibility);
    if (categoryId) qb.where('r.category_id', categoryId);
    if (userId) qb.where('r.user_id', userId);
    if (featured !== undefined) qb.where('r.is_featured', featured);
    if (dateFrom) qb.where('r.created_at', '>=', dateFrom);
    if (dateTo) qb.where('r.created_at', '<', db.raw("?::date + interval '1 day'", [dateTo]));
    if (reported) {
      qb.whereExists(
        db('reports as rp')
          .whereRaw('rp.target_id = r.id')
          .where('rp.target_type', 'REEL')
          .where('rp.status', 'PENDING')
          .select(db.raw('1')),
      );
    }
    if (term) {
      const like = `%${escapeLike(term)}%`;
      qb.where(function () {
        this.whereILike('r.caption', like).orWhereILike('u.user_name', like).orWhereILike('u.display_name', like);
      });
    }
  };

  const [rows, [{ total }]] = await Promise.all([
    reelQuery()
      .select(
        db('reports as rp')
          .whereRaw('rp.target_id = r.id')
          .where('rp.target_type', 'REEL')
          .where('rp.status', 'PENDING')
          .count('*')
          .as('pending_reports'),
      )
      .modify(scope)
      .orderBy('r.created_at', 'desc')
      .limit(limit)
      .offset((page - 1) * limit) as Promise<Row[]>,
    db('reels as r').join('users as u', 'r.user_id', 'u.id').modify(scope).count({ total: '*' }),
  ]);

  const formatted = await hydrate(rows, ADMIN_VIEWER(adminId));
  return {
    data: formatted.map((reel, i) => ({ ...reel, pendingReports: Number(rows[i]?.['pending_reports'] ?? 0) })),
    total: Number(total),
    page,
    limit,
    totalPages: Math.ceil(Number(total) / limit),
  };
}

/** Headline numbers for the admin Reels page. */
export async function adminStats() {
  const [statusRows, [totals], [uploads], [reports], [failures], [total]] = await Promise.all([
    db('reels').whereNull('deleted_at').groupBy('status').select('status').count({ total: '*' }),
    db('reels').whereNull('deleted_at').sum({ views: 'view_count', likes: 'like_count', comments: 'comment_count', shares: 'share_count', saves: 'save_count' }),
    db('reels').where('created_at', '>', db.raw("now() - interval '7 days'")).count({ total: '*' }),
    db('reports').whereIn('target_type', ['REEL', 'REEL_COMMENT']).where({ status: 'PENDING' }).count({ total: '*' }),
    db('reel_processing_jobs').where({ status: 'FAILED' }).where('created_at', '>', db.raw("now() - interval '7 days'")).count({ total: '*' }),
    db('reels').whereNull('deleted_at').count({ total: '*' }),
  ]);
  const [queue] = await db('reel_processing_jobs').whereIn('status', ['QUEUED', 'RUNNING']).count({ total: '*' });

  const t = totals as Row;
  return {
    byStatus: Object.fromEntries((statusRows as Row[]).map((s) => [s['status'] as string, Number(s['total'])])),
    total: Number((total as Row)['total']),
    totals: {
      views: Number(t['views'] ?? 0),
      likes: Number(t['likes'] ?? 0),
      comments: Number(t['comments'] ?? 0),
      shares: Number(t['shares'] ?? 0),
      saves: Number(t['saves'] ?? 0),
    },
    uploadsLast7Days: Number((uploads as Row)['total']),
    pendingReports: Number((reports as Row)['total']),
    processingFailuresLast7Days: Number((failures as Row)['total']),
    processingQueue: Number((queue as Row)['total']),
    ffmpegAvailable,
  };
}

async function moderate(
  reelId: string,
  adminId: string,
  allowedFrom: string[],
  fields: Row,
  action: string,
  notify?: { type: notificationsService.NotificationType; message: string; params?: Row },
) {
  const row = await loadRow(reelId);
  if (!allowedFrom.includes(row['status'] as string)) {
    throw new AppError(409, `A reel that is ${String(row['status']).toLowerCase()} cannot be ${action.toLowerCase()}`, 'REEL_INVALID_STATE');
  }

  await db('reels').where({ id: reelId }).update({ ...fields, updated_at: db.fn.now() });
  await syncMediaLocation(reelId);

  if (notify && row['user_id'] !== adminId) {
    await notificationsService.create(row['user_id'] as string, notify.type, notify.message, reelId, undefined, notify.params ?? {});
  }
  await logAudit(adminId, `REEL_${action}`, { previousStatus: row['status'], ...(notify?.params ?? {}) }, 'reels', reelId);
  return formatOne(reelId, ADMIN_VIEWER(adminId));
}

export async function approve(reelId: string, adminId: string) {
  return moderate(
    reelId,
    adminId,
    ['PENDING', 'REJECTED'],
    {
      status: 'APPROVED',
      rejection_reason: null,
      published_at: db.raw("COALESCE(published_at, date_trunc('milliseconds', now()))"),
    },
    'APPROVED',
    { type: 'REEL_APPROVED', message: 'Your reel has been approved.' },
  );
}

/** Non-destructive: the creator keeps the reel, sees the reason, and can edit and resubmit. */
export async function reject(reelId: string, adminId: string, reason?: string) {
  return moderate(
    reelId,
    adminId,
    ['PENDING'],
    { status: 'REJECTED', rejection_reason: reason ?? null, is_featured: false },
    'REJECTED',
    {
      type: 'REEL_REJECTED',
      message: reason ? `Your reel was not approved: ${reason}` : 'Your reel was not approved.',
      params: reason ? { reason } : {},
    },
  );
}

/** Takes a live reel down without deleting it (e.g. while a report is reviewed). */
export async function hide(reelId: string, adminId: string, reason: string) {
  const result = await moderate(
    reelId,
    adminId,
    ['APPROVED'],
    { status: 'HIDDEN', rejection_reason: reason, is_featured: false },
    'HIDDEN',
    {
      type: 'REEL_REMOVED',
      message: `Your reel was hidden by an admin: ${reason}`,
      params: { reason },
    },
  );
  await reportsService.resolvePendingReportsForTarget('REEL', reelId, adminId, 'Reel hidden by admin');
  return result;
}

export async function unhide(reelId: string, adminId: string) {
  return moderate(reelId, adminId, ['HIDDEN'], { status: 'APPROVED', rejection_reason: null }, 'UNHIDDEN', {
    type: 'REEL_APPROVED',
    message: 'Your reel is visible again.',
  });
}

export async function setFeatured(reelId: string, adminId: string, featured: boolean) {
  const row = await loadRow(reelId);
  if (featured && !isPubliclyVisibleRow(row)) {
    throw new AppError(409, 'Only published public reels can be featured', 'REEL_NOT_FEATURABLE');
  }
  await db('reels').where({ id: reelId }).update({ is_featured: featured, updated_at: db.fn.now() });
  await logAudit(adminId, featured ? 'REEL_FEATURED' : 'REEL_UNFEATURED', {}, 'reels', reelId);
  return formatOne(reelId, ADMIN_VIEWER(adminId));
}

// ---------------------------------------------------------------------------
// Housekeeping (run by the processing worker)
// ---------------------------------------------------------------------------

/** Deletes files that have outlived their retention period. */
export async function sweepExpiredFiles(failedSourceHours: number, deletedMediaDays: number, sourceRetentionDays: number): Promise<void> {
  const staleSources = (await db('reels')
    .whereNotNull('source_file')
    .where(function () {
      this.where(function () {
        this.where('status', 'FAILED').where('updated_at', '<', db.raw(`now() - interval '${failedSourceHours} hours'`));
      })
        .orWhereNotNull('deleted_at')
        // The original of a successfully processed reel is kept for a while (so
        // it can be re-processed without a re-upload), then swept like any other.
        .orWhere(function () {
          this.whereNotIn('status', ['PROCESSING', 'FAILED']).where(
            'created_at',
            '<',
            db.raw(`now() - interval '${sourceRetentionDays} days'`),
          );
        });
    })
    .select('id', 'source_file')
    .limit(200)) as Row[];
  for (const reel of staleSources) {
    deleteReelSource(reel['source_file']);
    await db('reels').where({ id: reel['id'] }).update({ source_file: null });
  }

  const deleted = (await db('reels')
    .whereNotNull('video_file')
    .where('deleted_at', '<', db.raw(`now() - interval '${deletedMediaDays} days'`))
    .select('id', 'video_file', 'cover_file')
    .limit(200)) as Row[];
  for (const reel of deleted) {
    deleteReelMedia([reel['video_file'] as string, reel['cover_file'] as string | null]);
    await db('reels').where({ id: reel['id'] }).update({ video_file: null, cover_file: null, is_public_media: false });
  }
}

// ---------------------------------------------------------------------------
// Reels shared into chat
// ---------------------------------------------------------------------------

/** What a chat bubble shows for a shared reel. `available: false` once it is no longer public. */
export interface SharedReelCard {
  id: string;
  available: boolean;
  caption?: string | null;
  coverUrl?: string | null;
  durationMs?: number | null;
  aspectRatio?: number | null;
  user?: { id: string; userName: string | null; displayName: string | null; avatar: string | null };
}

/**
 * Cards for reels shared in chat messages. Only reels that are publicly
 * visible right now get details; anything else (hidden, deleted, made
 * private, author blocked) comes back as `{ id, available: false }`.
 */
export async function sharedReelCards(reelIds: string[]): Promise<Map<string, SharedReelCard>> {
  const ids = [...new Set(reelIds.filter((id) => UUID.test(id)))];
  const cards = new Map<string, SharedReelCard>();
  for (const id of ids) cards.set(id, { id, available: false });
  if (!ids.length || !env.REELS_ENABLED) return cards;

  const qb = reelQuery().whereIn('r.id', ids);
  wherePubliclyVisible(qb);
  for (const row of (await qb) as Row[]) {
    const id = row['id'] as string;
    cards.set(id, {
      id,
      available: true,
      caption: (row['caption'] as string | null) ?? null,
      coverUrl: row['is_public_media'] && isSafeReelFile(row['cover_file']) ? publicMediaUrl(row['cover_file']) : null,
      durationMs: (row['duration_ms'] as number | null) ?? null,
      aspectRatio: row['aspect_ratio'] != null ? Number(row['aspect_ratio']) : null,
      user: {
        id: row['user_id'] as string,
        userName: (row['user_name'] as string | null) ?? null,
        displayName: (row['display_name'] as string | null) ?? null,
        avatar: (row['avatar'] as string | null) ?? null,
      },
    });
  }
  return cards;
}

/** Checks a reel can be sent in a chat (published, public, visible to the sender) and counts the share. */
/** Throws unless `senderId` may share this reel in a message (published, public, reels enabled). Counts nothing. */
export async function assertShareableInChat(reelId: string, senderId: string): Promise<void> {
  if (!env.REELS_ENABLED) throw NOT_FOUND();
  const row = await loadViewableRow(reelId, { id: senderId, isAdmin: false });
  if (!isPubliclyVisibleRow(row)) throw new AppError(409, 'Only published public reels can be shared', 'REEL_NOT_SHAREABLE');
}

/** Counts one share. Chat calls it only after the message is stored, so a failed send never inflates the count. */
export async function countChatShare(reelId: string): Promise<void> {
  await db('reels').where({ id: reelId }).increment('share_count', 1);
}

export async function shareInChat(reelId: string, senderId: string): Promise<void> {
  await assertShareableInChat(reelId, senderId);
  await countChatShare(reelId);
}
