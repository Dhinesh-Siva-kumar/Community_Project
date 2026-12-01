import * as fs from 'fs';
import * as path from 'path';
import { env } from '../config/env';
import { STAGING_BASE } from './storage';

/**
 * With object storage, tmp-uploads/ only holds files for a few moments. A crash or a
 * failed upload can leave one behind; this removes them once they are clearly stale.
 */
const SWEEP_INTERVAL_MS = 6 * 60 * 60 * 1000;
const MIN_AGE_HOURS = 24;
/** Reel sources wait here until processed (or offloaded); the reels sweep owns them. */
const KEPT_DIR = path.join(STAGING_BASE, 'private', 'reels', 'source');

export async function sweepStagedFiles(
  olderThanHours: number = Math.max(MIN_AGE_HOURS, env.CHAT_ORPHAN_UPLOAD_HOURS),
  dir: string = STAGING_BASE,
): Promise<number> {
  const cutoff = Date.now() - olderThanHours * 60 * 60 * 1000;
  let children: fs.Dirent[];
  try {
    children = await fs.promises.readdir(dir, { withFileTypes: true });
  } catch {
    return 0; // not created yet
  }
  let removed = 0;
  for (const child of children) {
    const full = path.join(dir, child.name);
    if (child.isDirectory()) {
      if (full !== KEPT_DIR) removed += await sweepStagedFiles(olderThanHours, full);
      continue;
    }
    try {
      if ((await fs.promises.stat(full)).mtimeMs < cutoff) {
        await fs.promises.rm(full, { force: true });
        removed++;
      }
    } catch {
      // vanished meanwhile
    }
  }
  return removed;
}

let sweepHandle: ReturnType<typeof setInterval> | null = null;

export function startStagingSweeper(): void {
  if (sweepHandle) return;
  const run = (): void => {
    sweepStagedFiles()
      .then((n) => { if (n) console.log(`[Storage] Removed ${n} stale temporary file(s)`); })
      .catch((err) => console.error('[Storage] Temporary file sweep failed:', err));
  };
  run();
  sweepHandle = setInterval(run, SWEEP_INTERVAL_MS);
  sweepHandle.unref();
}
