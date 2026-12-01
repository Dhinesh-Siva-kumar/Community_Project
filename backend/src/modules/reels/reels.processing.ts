import { execFile, spawn } from 'child_process';
import * as fs from 'fs';
import * as os from 'os';
import { v4 as uuidv4 } from 'uuid';
import db from '../../config/db';
import { env } from '../../config/env';
import * as notificationsService from '../notifications/notifications.service';
import {
  REELS_PRIVATE_MEDIA_DIR,
  deleteReelMedia,
  deleteReelSource,
  ensureReelDirs,
  isSafeReelFile,
  isSafeTrackFile,
  mediaRef,
  offloadReelSource,
  sourceRef,
  trackRef,
} from '../../services/reel-storage.service';
import { storage, ObjectNotFoundError, ObjectRef } from '../../services/storage';
import {
  REEL_DELETED_MEDIA_RETENTION_DAYS,
  REEL_FAILED_SOURCE_RETENTION_HOURS,
  REEL_FFMPEG_TIMEOUT_MS,
  REEL_JOB_MAX_ATTEMPTS,
  REEL_MIN_DURATION_MS,
  REEL_MIN_HEIGHT,
  REEL_MIN_WIDTH,
  REEL_OUTPUT_MAX_LONG_EDGE,
  REEL_OUTPUT_MAX_SHORT_EDGE,
  REEL_SOURCE_RETENTION_DAYS,
} from './reels.constants';
import { publishWhenReady, setFfmpegAvailable, sweepExpiredFiles } from './reels.service';

/**
 * Reel processing worker.
 *
 * There is no queue service in this deployment (one pm2 process, no Redis), so
 * the queue is the `reel_processing_jobs` table, polled in-process — the same
 * "single instance, setInterval" trade-off as services/digest.service.ts. Jobs
 * are claimed with FOR UPDATE SKIP LOCKED, so running a second instance later
 * would be safe; it just is not needed today.
 *
 * One job runs at a time: transcoding is CPU-heavy and shares the machine with
 * the API, so the encoder is also run at below-normal priority.
 */

type Row = Record<string, unknown>;

/** A failure the creator can act on; anything else is treated as transient and retried. */
class ReelProcessingError extends Error {
  constructor(public readonly code: string, message: string) {
    super(message);
  }
}

// ---------------------------------------------------------------------------
// ffmpeg / ffprobe
// ---------------------------------------------------------------------------

function run(command: string, args: string[], timeoutMs: number, lowPriority = false): Promise<string> {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, { windowsHide: true, stdio: ['ignore', 'ignore', 'pipe'] });
    if (lowPriority && child.pid) {
      try {
        os.setPriority(child.pid, os.constants.priority.PRIORITY_BELOW_NORMAL);
      } catch {
        // not fatal — it just runs at normal priority
      }
    }

    let stderr = '';
    child.stderr.on('data', (chunk: Buffer) => {
      // Keep only the tail: ffmpeg is chatty and the last lines hold the error.
      stderr = (stderr + chunk.toString('utf8')).slice(-4000);
    });

    const timer = setTimeout(() => {
      child.kill('SIGKILL');
      reject(new Error(`${command} timed out after ${timeoutMs}ms`));
    }, timeoutMs);

    child.on('error', (err) => {
      clearTimeout(timer);
      reject(err);
    });
    child.on('close', (code) => {
      clearTimeout(timer);
      if (code === 0) resolve(stderr);
      else reject(new Error(`${command} exited with code ${code}: ${stderr.slice(-800)}`));
    });
  });
}

function version(command: string): Promise<boolean> {
  return new Promise((resolve) => {
    execFile(command, ['-version'], { windowsHide: true, timeout: 10_000 }, (err) => resolve(!err));
  });
}

interface ProbeResult {
  durationMs: number;
  width: number;
  height: number;
  hasAudio: boolean;
  videoCodec: string;
}

/** Reads the real container/stream facts; this is what "validate actual media content" means here. */
export function probe(filePath: string): Promise<ProbeResult> {
  return new Promise((resolve, reject) => {
    execFile(
      env.FFPROBE_PATH,
      ['-v', 'error', '-print_format', 'json', '-show_format', '-show_streams', filePath],
      { windowsHide: true, timeout: 30_000, maxBuffer: 4 * 1024 * 1024 },
      (err, stdout) => {
        if (err) {
          reject(new ReelProcessingError('REEL_INVALID_MEDIA', 'The file is not a readable video'));
          return;
        }
        try {
          const info = JSON.parse(stdout) as {
            format?: { duration?: string };
            streams?: Array<{
              codec_type?: string;
              codec_name?: string;
              width?: number;
              height?: number;
              duration?: string;
              tags?: { rotate?: string };
              side_data_list?: Array<{ rotation?: number }>;
            }>;
          };
          const video = info.streams?.find((s) => s.codec_type === 'video' && s.codec_name !== 'mjpeg');
          if (!video || !video.width || !video.height) {
            reject(new ReelProcessingError('REEL_INVALID_MEDIA', 'The file has no video track'));
            return;
          }
          const seconds = Number(info.format?.duration ?? video.duration ?? 0);
          if (!Number.isFinite(seconds) || seconds <= 0) {
            reject(new ReelProcessingError('REEL_INVALID_MEDIA', 'The video has no readable duration'));
            return;
          }
          // Phone videos are often stored sideways with a rotation flag.
          const rotation = Math.abs(Number(video.side_data_list?.find((d) => d.rotation !== undefined)?.rotation ?? video.tags?.rotate ?? 0));
          const sideways = rotation === 90 || rotation === 270;
          resolve({
            durationMs: Math.round(seconds * 1000),
            width: sideways ? video.height : video.width,
            height: sideways ? video.width : video.height,
            hasAudio: !!info.streams?.some((s) => s.codec_type === 'audio'),
            videoCodec: video.codec_name ?? 'unknown',
          });
        } catch {
          reject(new ReelProcessingError('REEL_INVALID_MEDIA', 'The file is not a readable video'));
        }
      },
    );
  });
}

const seconds = (ms: number): string => (ms / 1000).toFixed(3);

// ---------------------------------------------------------------------------
// One job
// ---------------------------------------------------------------------------

interface ReelJobParams {
  trimStartMs?: number;
  trimEndMs?: number | null;
  muted?: boolean;
  coverTimeMs?: number | null;
  trackId?: string | null;
  trackStartMs?: number;
  originalVolume?: number;
  musicVolume?: number;
}

/** Runs `fn` on a local copy of a stored input; a missing one is a failure the creator is told about. */
async function withInput(ref: ObjectRef, gone: ReelProcessingError, fn: (filePath: string) => Promise<void>): Promise<void> {
  try {
    await storage.withLocalFile(ref, fn);
  } catch (err) {
    throw err instanceof ObjectNotFoundError ? gone : err;
  }
}

async function processReel(job: Row): Promise<void> {
  const reelId = job['reel_id'] as string;
  const reel = (await db('reels').where({ id: reelId }).first()) as Row | undefined;
  if (!reel || reel['deleted_at']) throw new ReelProcessingError('REEL_DELETED', 'The reel was deleted');
  const sourceGone = new ReelProcessingError('REEL_SOURCE_GONE', 'The uploaded file is no longer available');
  if (!isSafeReelFile(reel['source_file'])) throw sourceGone;

  const params = (typeof job['params'] === 'string' ? JSON.parse(job['params']) : job['params'] ?? {}) as ReelJobParams;

  await withInput(sourceRef(reel['source_file']), sourceGone, async (source) => {
    // Optional background music (admin library). The file outlives a soft-deleted
    // track, so a job queued before the track was removed still completes.
    if (!params.trackId) return transcode(reelId, params, source, null);

    const trackGone = new ReelProcessingError('REEL_TRACK_UNAVAILABLE', 'The chosen music track is no longer available');
    const track = (await db('reel_tracks').where({ id: params.trackId }).first()) as Row | undefined;
    if (!track || !isSafeTrackFile(track['file_name'])) throw trackGone;
    return withInput(trackRef(track['file_name']), trackGone, (trackFile) => transcode(reelId, params, source, trackFile));
  });
}

async function transcode(reelId: string, params: ReelJobParams, source: string, trackFile: string | null): Promise<void> {
  const info = await probe(source);
  if (info.width < REEL_MIN_WIDTH || info.height < REEL_MIN_HEIGHT) {
    throw new ReelProcessingError('REEL_TOO_LOW_RES', `Video resolution must be at least ${REEL_MIN_WIDTH}x${REEL_MIN_HEIGHT}`);
  }

  const originalVolume = Math.min(100, Math.max(0, params.originalVolume ?? 100)) / 100;
  const musicVolume = Math.min(100, Math.max(0, params.musicVolume ?? 70)) / 100;

  // The trim window, clamped to what is really in the file.
  const start = Math.min(Math.max(0, params.trimStartMs ?? 0), info.durationMs);
  const end = Math.min(params.trimEndMs ?? info.durationMs, info.durationMs);
  const length = end - start;
  if (length < REEL_MIN_DURATION_MS) throw new ReelProcessingError('REEL_TOO_SHORT', 'The selected clip is too short');
  // Half a second of slack for container rounding on a clip cut at exactly the limit.
  if (length > env.REEL_MAX_DURATION_SEC * 1000 + 500) {
    throw new ReelProcessingError('REEL_TOO_LONG', `Reels can be at most ${env.REEL_MAX_DURATION_SEC} seconds`);
  }

  ensureReelDirs();
  const videoFile = `${uuidv4()}.mp4`;
  const coverFile = `${uuidv4()}.jpg`;
  const videoOut = storage.stagingPath(mediaRef(videoFile, false));
  const coverOut = storage.stagingPath(mediaRef(coverFile, false));
  // The video's own sound is dropped when asked, when there is none, or when its volume is 0.
  const keepOriginal = !params.muted && info.hasAudio && originalVolume > 0;
  const withMusic = !!trackFile && musicVolume > 0;
  const muted = !keepOriginal && !withMusic;

  // Fit inside the long/short edge caps without upscaling, cropping, padding or
  // distorting; even dimensions for H.264. Which cap applies to width vs. height
  // depends on the source's own orientation, so a landscape clip gets the same
  // pixel budget as a portrait one instead of being squeezed into a portrait box.
  const sourceIsPortrait = info.height >= info.width;
  const widthCap = sourceIsPortrait ? REEL_OUTPUT_MAX_SHORT_EDGE : REEL_OUTPUT_MAX_LONG_EDGE;
  const heightCap = sourceIsPortrait ? REEL_OUTPUT_MAX_LONG_EDGE : REEL_OUTPUT_MAX_SHORT_EDGE;
  const videoFilter = `scale=w='min(${widthCap},iw)':h='min(${heightCap},ih)':force_original_aspect_ratio=decrease:force_divisible_by=2,fps=fps='min(30,source_fps)'`;
  const aacArgs = ['-c:a', 'aac', '-b:a', '128k', '-ac', '2', '-ar', '44100'];

  // Input 1 is the music: looped when shorter than the clip, started where the
  // member chose, and cut off with the clip by the output -t below.
  const musicInput = withMusic
    ? ['-stream_loop', '-1', '-ss', seconds(Math.max(0, params.trackStartMs ?? 0)), '-i', trackFile as string]
    : [];
  let mapArgs: string[];
  if (withMusic && keepOriginal) {
    mapArgs = [
      '-filter_complex',
      `[0:v:0]${videoFilter}[v];[0:a:0]volume=${originalVolume}[a0];[1:a:0]volume=${musicVolume}[a1];` +
        '[a0][a1]amix=inputs=2:duration=first:dropout_transition=0:normalize=0[a]',
      '-map', '[v]', '-map', '[a]', ...aacArgs,
    ];
  } else if (withMusic) {
    mapArgs = [
      '-filter_complex',
      `[0:v:0]${videoFilter}[v];[1:a:0]volume=${musicVolume}[a]`,
      '-map', '[v]', '-map', '[a]', ...aacArgs,
    ];
  } else if (keepOriginal) {
    mapArgs = [
      '-filter_complex',
      `[0:v:0]${videoFilter}[v];[0:a:0]volume=${originalVolume}[a]`,
      '-map', '[v]', '-map', '[a]', ...aacArgs,
    ];
  } else {
    mapArgs = ['-filter_complex', `[0:v:0]${videoFilter}[v]`, '-map', '[v]', '-an'];
  }

  try {
    // H.264 + AAC in MP4 plays everywhere (including the .mov files iPhones
    // record, which is why reels can accept them when posts cannot).
    await run(
      env.FFMPEG_PATH,
      [
        '-y', '-hide_banner', '-loglevel', 'error',
        '-ss', seconds(start),
        '-i', source,
        ...musicInput,
        '-t', seconds(length),
        ...mapArgs,
        '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '26',
        '-maxrate', '2500k', '-bufsize', '5000k',
        '-pix_fmt', 'yuv420p', '-profile:v', 'high',
        // Strip GPS/device metadata, subtitles and data tracks from what gets published.
        '-map_metadata', '-1', '-sn', '-dn',
        // Index at the front so playback starts before the whole file has downloaded.
        '-movflags', '+faststart',
        '-threads', '2',
        videoOut,
      ],
      REEL_FFMPEG_TIMEOUT_MS,
      true,
    );

    const out = await probe(videoOut);
    const coverAt = Math.min(Math.max(0, (params.coverTimeMs ?? start) - start), Math.max(0, out.durationMs - 100));
    await run(
      env.FFMPEG_PATH,
      ['-y', '-hide_banner', '-loglevel', 'error', '-ss', seconds(coverAt), '-i', videoOut, '-frames:v', '1', '-q:v', '3', coverOut],
      60_000,
    );
    if (!fs.existsSync(coverOut)) {
      // A seek past the last keyframe yields no frame; fall back to the first one.
      await run(
        env.FFMPEG_PATH,
        ['-y', '-hide_banner', '-loglevel', 'error', '-i', videoOut, '-frames:v', '1', '-q:v', '3', coverOut],
        60_000,
      );
    }

    const { size } = await fs.promises.stat(videoOut);
    // Store the results before the row points at them.
    const hasCover = fs.existsSync(coverOut);
    await storage.commitFile(mediaRef(videoFile, false));
    if (hasCover) await storage.commitFile(mediaRef(coverFile, false));
    const updated = await db('reels')
      .where({ id: reelId })
      .whereNull('deleted_at')
      .update({
        status: 'DRAFT',
        video_file: videoFile,
        cover_file: hasCover ? coverFile : null,
        is_public_media: false,
        duration_ms: out.durationMs,
        width: out.width,
        height: out.height,
        source_width: info.width,
        source_height: info.height,
        aspect_ratio: out.height > 0 ? out.width / out.height : null,
        size_bytes: size,
        is_muted: muted,
        updated_at: db.fn.now(),
      });
    if (!updated) throw new ReelProcessingError('REEL_DELETED', 'The reel was deleted');
    // The original is kept (not deleted here) so a reel can be re-processed —
    // new music, a different crop — without asking the member to re-upload.
    // `sweepExpiredFiles` removes it after REEL_SOURCE_RETENTION_DAYS.
  } catch (err) {
    deleteReelMedia([videoFile, coverFile]);
    throw err;
  }
}

/** Records a job's outcome. Resolves true once the job is over, false when it was queued again. */
async function finishJob(job: Row, error: unknown): Promise<boolean> {
  const reelId = job['reel_id'] as string;
  const reel = (await db('reels').where({ id: reelId }).first()) as Row | undefined;

  if (!error) {
    await db('reel_processing_jobs')
      .where({ id: job['id'] })
      .update({ status: 'DONE', error_code: null, error_detail: null, finished_at: db.fn.now(), updated_at: db.fn.now() });
    if (reel && !reel['deleted_at']) {
      if (reel['publish_when_ready']) {
        await publishWhenReady(reelId);
      } else {
        await notificationsService.create(reel['user_id'] as string, 'REEL_READY', 'Your reel is ready to publish.', reelId);
      }
    }
    return true;
  }

  const permanent = error instanceof ReelProcessingError;
  const attempts = Number(job['attempts']);
  const detail = (error instanceof Error ? error.message : String(error)).slice(0, 1000);

  if (!permanent && attempts < REEL_JOB_MAX_ATTEMPTS) {
    // Transient (ffmpeg crash, disk hiccup): put it back for another attempt.
    console.warn(`[Reels] Job ${String(job['id'])} attempt ${attempts} failed, retrying: ${detail}`);
    await db('reel_processing_jobs')
      .where({ id: job['id'] })
      .update({ status: 'QUEUED', error_detail: detail, locked_at: null, updated_at: db.fn.now() });
    return false;
  }

  const code = permanent ? (error as ReelProcessingError).code : 'REEL_PROCESSING_FAILED';
  console.error(`[Reels] Job ${String(job['id'])} failed permanently (${code}): ${detail}`);
  await db('reel_processing_jobs')
    .where({ id: job['id'] })
    .update({ status: 'FAILED', error_code: code, error_detail: detail, finished_at: db.fn.now(), updated_at: db.fn.now() });

  if (reel && !reel['deleted_at']) {
    await db('reels').where({ id: reelId }).update({ status: 'FAILED', publish_when_ready: false, updated_at: db.fn.now() });
    // A file that can never work is not worth keeping for a retry.
    if (permanent && code !== 'REEL_TOO_LONG' && code !== 'REEL_TOO_SHORT') {
      deleteReelSource(reel['source_file']);
      await db('reels').where({ id: reelId }).update({ source_file: null });
    }
    await notificationsService.create(
      reel['user_id'] as string,
      'REEL_FAILED',
      'Your reel could not be processed.',
      reelId,
      undefined,
      { code },
    );
  }
  return true;
}

// ---------------------------------------------------------------------------
// Queue loop
// ---------------------------------------------------------------------------

const POLL_INTERVAL_MS = 5_000;
const SWEEP_INTERVAL_MS = 60 * 60 * 1000;

let started = false;
let busy = false;
let available = false;
let lastSweep = 0;

async function claimNextJob(): Promise<Row | undefined> {
  const result = await db.raw(
    `UPDATE reel_processing_jobs
        SET status = 'RUNNING', attempts = attempts + 1, locked_at = now(),
            started_at = COALESCE(started_at, now()), updated_at = now()
      WHERE id = (
        SELECT id FROM reel_processing_jobs
         WHERE status = 'QUEUED'
         ORDER BY created_at
         LIMIT 1
         FOR UPDATE SKIP LOCKED
      )
      RETURNING *`,
  );
  return (result as { rows: Row[] }).rows[0];
}

async function drain(): Promise<void> {
  if (busy || !available) return;
  busy = true;
  try {
    for (let job = await claimNextJob(); job; job = await claimNextJob()) {
      let failure: unknown = null;
      try {
        await processReel(job);
      } catch (err) {
        failure = err ?? new Error('Unknown processing error');
      }
      if (await finishJob(job, failure)) {
        const done = (await db('reels').where({ id: job['reel_id'] }).first('source_file')) as Row | undefined;
        await offloadReelSource(done?.['source_file']);
      }
    }

    if (Date.now() - lastSweep > SWEEP_INTERVAL_MS) {
      lastSweep = Date.now();
      await sweepExpiredFiles(REEL_FAILED_SOURCE_RETENTION_HOURS, REEL_DELETED_MEDIA_RETENTION_DAYS, REEL_SOURCE_RETENTION_DAYS);
    }
  } catch (err) {
    console.error('[Reels] Worker error:', err);
  } finally {
    busy = false;
  }
}

/** Nudges the worker right after an upload instead of waiting for the next poll. */
export function kickReelWorker(): void {
  setImmediate(() => {
    drain().catch((err) => console.error('[Reels] Worker error:', err));
  });
}

export function isFfmpegAvailable(): boolean {
  return available;
}

/**
 * Checks for ffmpeg and starts polling. Safe to call when reels are disabled
 * (it does nothing) and when ffmpeg is missing (uploads then answer 503 and
 * the rest of the app is unaffected).
 */
export async function startReelWorker(): Promise<void> {
  if (started || !env.REELS_ENABLED) return;
  started = true;
  ensureReelDirs();

  const [ffmpeg, ffprobe] = await Promise.all([version(env.FFMPEG_PATH), version(env.FFPROBE_PATH)]);
  available = ffmpeg && ffprobe;
  setFfmpegAvailable(available);
  if (!available) {
    console.warn(
      `[Reels] ffmpeg/ffprobe not found (FFMPEG_PATH=${env.FFMPEG_PATH}, FFPROBE_PATH=${env.FFPROBE_PATH}). ` +
        'Reel uploads are disabled until it is installed; existing reels still play.',
    );
    return;
  }

  // This process is the only worker, so anything still RUNNING was interrupted
  // by a restart. Requeue it (or give up if it has used its attempts).
  await db('reel_processing_jobs')
    .where({ status: 'RUNNING' })
    .where('attempts', '<', REEL_JOB_MAX_ATTEMPTS)
    .update({ status: 'QUEUED', locked_at: null, updated_at: db.fn.now() });
  const abandoned = (await db('reel_processing_jobs')
    .where({ status: 'RUNNING' })
    .update({ status: 'FAILED', error_code: 'REEL_PROCESSING_FAILED', finished_at: db.fn.now(), updated_at: db.fn.now() })
    .returning('reel_id')) as Row[];
  if (abandoned.length) {
    await db('reels')
      .whereIn('id', abandoned.map((j) => j['reel_id'] as string))
      .where({ status: 'PROCESSING' })
      .update({ status: 'FAILED', updated_at: db.fn.now() });
  }

  setInterval(() => {
    drain().catch((err) => console.error('[Reels] Worker error:', err));
  }, POLL_INTERVAL_MS).unref();
  kickReelWorker();
  console.log(`[Reels] Processing worker started (output dir: ${REELS_PRIVATE_MEDIA_DIR}).`);
}
