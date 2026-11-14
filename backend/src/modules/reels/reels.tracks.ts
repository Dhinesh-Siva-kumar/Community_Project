import { execFile } from 'child_process';
import { Request, Response, NextFunction } from 'express';
import db from '../../config/db';
import { env } from '../../config/env';
import { AppError } from '../../middleware/errorHandler';
import { logAudit } from '../../services/audit.service';
import { deleteTrackFile, trackPath, trackUrl } from '../../services/reel-storage.service';
import { CreateReelTrackDto, UpdateReelTrackDto } from './reels.dto';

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

function format(row: Row, admin: boolean) {
  return {
    id: row['id'],
    title: row['title'],
    artist: row['artist'],
    mood: row['mood'] ?? null,
    credit: row['credit'] ?? null,
    durationMs: row['duration_ms'],
    url: trackUrl(row['file_name'] as string),
    ...(admin ? { isActive: !!row['is_active'], createdAt: row['created_at'] } : {}),
  };
}

export async function listTracks(opts: { q?: string; mood?: string; admin: boolean }) {
  const query = db('reel_tracks').whereNull('deleted_at').orderBy('title', 'asc');
  if (!opts.admin) query.where({ is_active: true });
  if (opts.mood) query.where({ mood: opts.mood });
  if (opts.q) {
    const like = `%${opts.q.replace(/[\\%_]/g, (c) => `\\${c}`)}%`;
    query.where((b) => b.whereILike('title', like).orWhereILike('artist', like));
  }
  const rows = (await query.limit(300)) as Row[];
  return rows.map((r) => format(r, opts.admin));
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
    const durationMs = await probeAudioMs(trackPath(file.filename));
    if (durationMs < TRACK_MIN_MS) throw new AppError(400, 'A track must be at least 5 seconds long', 'REEL_TRACK_TOO_SHORT');
    if (durationMs > TRACK_MAX_MS) throw new AppError(400, 'A track can be at most 10 minutes long', 'REEL_TRACK_TOO_LONG');
    const [row] = await db('reel_tracks')
      .insert({
        title: data.title,
        artist: data.artist,
        mood: data.mood ?? null,
        credit: data.credit ?? null,
        duration_ms: durationMs,
        file_name: file.filename,
        created_by: adminId,
      })
      .returning('*');
    await logAudit(adminId, 'REEL_TRACK_CREATED', { title: data.title, artist: data.artist }, 'reel_tracks', String((row as Row)['id']));
    return format(row as Row, true);
  } catch (err) {
    deleteTrackFile(file.filename);
    throw err;
  }
}

export async function updateTrack(adminId: string, id: string, body: unknown) {
  const data = UpdateReelTrackDto.parse(body ?? {});
  const patch: Row = { updated_at: db.fn.now() };
  if (data.title !== undefined) patch['title'] = data.title;
  if (data.artist !== undefined) patch['artist'] = data.artist;
  if (data.mood !== undefined) patch['mood'] = data.mood;
  if (data.credit !== undefined) patch['credit'] = data.credit;
  if (data.isActive !== undefined) patch['is_active'] = data.isActive;
  const [row] = await db('reel_tracks').where({ id }).whereNull('deleted_at').update(patch).returning('*');
  if (!row) throw NOT_FOUND();
  await logAudit(adminId, 'REEL_TRACK_UPDATED', data as Record<string, unknown>, 'reel_tracks', id);
  return format(row as Row, true);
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
