import { execFile } from 'child_process';
import { Request, Response, NextFunction } from 'express';
import db from '../../config/db';
import { env } from '../../config/env';
import { AppError } from '../../middleware/errorHandler';
import { logAudit } from '../../services/audit.service';
import { deleteTrackFile, trackRef, trackUrl } from '../../services/reel-storage.service';
import { storage } from '../../services/storage';
import { CreateReelTrackDto, UpdateReelTrackDto } from './reels.dto';
import { REEL_TRACK_ARTIST_PLACEHOLDERS } from './reels.constants';

type Row = Record<string, unknown>;

const TRACK_MIN_MS = 5_000;
const TRACK_MAX_MS = 10 * 60 * 1000;
const NOT_FOUND = () => new AppError(404, 'Track not found', 'REEL_TRACK_NOT_FOUND');

/** Length of an audio file according to ffprobe; rejects files with no audio stream. */
function probeAudioMs(file: string): Promise<number> {
  return new Promise((resolve, reject) => {
    execFile(
      env.FFPROBE_PATH,
      ['-v', 'error', '-print_format', 'json', '-show_format', '-show_streams', file],
      { windowsHide: true, timeout: 30_000, maxBuffer: 2 * 1024 * 1024 },
      (err, stdout) => {
        const invalid = () => new AppError(400, 'The file is not a readable audio track', 'REEL_TRACK_INVALID');
        if (err) return reject(invalid());
        try {
          const info = JSON.parse(stdout) as { format?: { duration?: string }; streams?: Array<{ codec_type?: string }> };
          const seconds = Number(info.format?.duration ?? 0);
          if (!info.streams?.some((s) => s.codec_type === 'audio') || !Number.isFinite(seconds) || seconds <= 0) {
            return reject(invalid());
          }
          resolve(Math.round(seconds * 1000));
        } catch {
          reject(invalid());
        }
      },
    );
  });
}

const isPlaceholderArtist = (artist: unknown): boolean =>
  (REEL_TRACK_ARTIST_PLACEHOLDERS as readonly string[]).includes(String(artist ?? '').trim().toLowerCase());

function format(row: Row, admin: boolean) {
  return {
    id: row['id'],
    title: row['title'],
    artist: row['artist'],
    mood: row['mood'] ?? null,
    credit: row['credit'] ?? null,
    durationMs: row['duration_ms'],
    url: trackUrl(row['file_name'] as string),
    ...(admin
      ? {
          isActive: !!row['is_active'],
          createdAt: row['created_at'],
          source: row['source'] ?? null,
          licenceType: row['licence_type'] ?? null,
          addedBy: row['added_by_id'] ? { id: row['added_by_id'], displayName: row['added_by_name'] ?? null } : null,
          needsLicenceInfo: !row['source'] || !row['licence_type'] || isPlaceholderArtist(row['artist']),
        }
      : {}),
  };
}

export async function listTracks(opts: { q?: string; mood?: string; admin: boolean }) {
  const query = db('reel_tracks as rt').whereNull('rt.deleted_at').orderBy('rt.title', 'asc');
  if (opts.admin) {
    query
      .leftJoin('users as au', 'rt.created_by', 'au.id')
      .select('rt.*', 'au.id as added_by_id', 'au.display_name as added_by_name');
  } else {
    query.select('rt.*').where({ 'rt.is_active': true });
  }
  if (opts.mood) query.where({ 'rt.mood': opts.mood });
  if (opts.q) {
    const like = `%${opts.q.replace(/[\\%_]/g, (c) => `\\${c}`)}%`;
    query.where((b) => b.whereILike('rt.title', like).orWhereILike('rt.artist', like));
  }
  const rows = (await query.limit(300)) as Row[];
  return rows.map((r) => format(r, opts.admin));
}

async function loadTrackWithAddedBy(id: string): Promise<Row> {
  const row = (await db('reel_tracks as rt')
    .leftJoin('users as au', 'rt.created_by', 'au.id')
    .where('rt.id', id)
    .select('rt.*', 'au.id as added_by_id', 'au.display_name as added_by_name')
    .first()) as Row | undefined;
  if (!row) throw NOT_FOUND();
  return row;
}

/** Loads a track a member may attach to a reel. */
export async function getUsableTrack(trackId: string): Promise<Row> {
  const row = (await db('reel_tracks').where({ id: trackId, is_active: true }).whereNull('deleted_at').first()) as Row | undefined;
  if (!row) throw new AppError(400, 'That music track is no longer available', 'REEL_TRACK_NOT_FOUND');
  return row;
}

export async function createTrack(adminId: string, file: Express.Multer.File, body: unknown) {
  try {
    const data = CreateReelTrackDto.parse(body ?? {});
    // Probed where multer left it, then stored.
    const durationMs = await probeAudioMs(storage.stagingPath(trackRef(file.filename)));
    if (durationMs < TRACK_MIN_MS) throw new AppError(400, 'A track must be at least 5 seconds long', 'REEL_TRACK_TOO_SHORT');
    if (durationMs > TRACK_MAX_MS) throw new AppError(400, 'A track can be at most 10 minutes long', 'REEL_TRACK_TOO_LONG');
    await storage.commitFile(trackRef(file.filename));
    const [row] = await db('reel_tracks')
      .insert({
        title: data.title,
        artist: data.artist,
        mood: data.mood ?? null,
        credit: data.credit ?? null,
        source: data.source,
        licence_type: data.licenceType,
        duration_ms: durationMs,
        file_name: file.filename,
        created_by: adminId,
      })
      .returning('*');
    const id = String((row as Row)['id']);
    await logAudit(adminId, 'REEL_TRACK_CREATED', { title: data.title, artist: data.artist, licenceType: data.licenceType }, 'reel_tracks', id);
    return format(await loadTrackWithAddedBy(id), true);
  } catch (err) {
    deleteTrackFile(file.filename);
    throw err;
  }
}

export async function updateTrack(adminId: string, id: string, body: unknown) {
  const data = UpdateReelTrackDto.parse(body ?? {});
  const existing = (await db('reel_tracks').where({ id }).whereNull('deleted_at').first()) as Row | undefined;
  if (!existing) throw NOT_FOUND();

  const finalSource = data.source !== undefined ? data.source : existing['source'];
  const finalLicenceType = data.licenceType !== undefined ? data.licenceType : existing['licence_type'];
  // A track that stays (or becomes) available to members needs its source and licence on record.
  // Switching a track OFF is always allowed, so an admin can hide an undocumented track
  // while its rights are checked.
  const finalActive = data.isActive !== undefined ? data.isActive : !!existing['is_active'];
  if (finalActive && (!finalSource || !finalLicenceType)) {
    throw new AppError(400, 'Source and licence type are required', 'REEL_TRACK_LICENCE_REQUIRED');
  }

  const patch: Row = { updated_at: db.fn.now() };
  if (data.title !== undefined) patch['title'] = data.title;
  if (data.artist !== undefined) patch['artist'] = data.artist;
  if (data.mood !== undefined) patch['mood'] = data.mood;
  if (data.credit !== undefined) patch['credit'] = data.credit;
  if (data.source !== undefined) patch['source'] = data.source;
  if (data.licenceType !== undefined) patch['licence_type'] = data.licenceType;
  if (data.isActive !== undefined) patch['is_active'] = data.isActive;
  const [row] = await db('reel_tracks').where({ id }).whereNull('deleted_at').update(patch).returning('*');
  if (!row) throw NOT_FOUND();
  await logAudit(adminId, 'REEL_TRACK_UPDATED', { ...data, licenceType: finalLicenceType } as Record<string, unknown>, 'reel_tracks', id);
  return format(await loadTrackWithAddedBy(id), true);
}

/**
 * Soft delete: the file stays so a reel still being processed with this track
 * can finish; published reels already contain the audio.
 */
export async function removeTrack(adminId: string, id: string) {
  const n = await db('reel_tracks').where({ id }).whereNull('deleted_at').update({ deleted_at: db.fn.now(), is_active: false });
  if (!n) throw NOT_FOUND();
  await logAudit(adminId, 'REEL_TRACK_REMOVED', {}, 'reel_tracks', id);
  return { message: 'Track removed' };
}

// ── HTTP layer ──────────────────────────────────────────────────────────────

const isAdminUser = (req: Request): boolean => ['ADMIN', 'SUPER_ADMIN'].includes(String(req.user?.role));
const str = (v: unknown): string | undefined => (typeof v === 'string' && v.trim() ? v.trim().slice(0, 100) : undefined);

export async function list(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(
      await listTracks({
        q: str(req.query['q']),
        mood: str(req.query['mood']),
        admin: isAdminUser(req) && req.query['all'] === '1',
      }),
    );
  } catch (err) { next(err); }
}

export async function create(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.file) throw new AppError(400, 'An audio file is required', 'REEL_TRACK_REQUIRED');
    res.status(201).json(await createTrack(req.user!.sub, req.file, req.body));
  } catch (err) {
    if (req.file) deleteTrackFile(req.file.filename);
    next(err);
  }
}

export async function update(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await updateTrack(req.user!.sub, String(req.params['trackId']), req.body)); } catch (err) { next(err); }
}

export async function remove(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await removeTrack(req.user!.sub, String(req.params['trackId']))); } catch (err) { next(err); }
}
