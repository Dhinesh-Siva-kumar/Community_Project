import db from '../config/db';
import { AppError } from '../middleware/errorHandler';

const UPLOAD_PREFIX = '/uploads/';

/** Records `storedPath` (e.g. `/uploads/posts/x.png`) as uploaded by `userId`. Best-effort: never fails the upload. */
export async function recordUpload(storedPath: string, userId: string): Promise<void> {
  try {
    await db('upload_ownership').insert({ path: storedPath, user_id: userId }).onConflict('path').ignore();
  } catch (err) {
    console.error('[UploadOwnership] could not record upload', err instanceof Error ? err.message : err);
  }
}

/**
 * Rejects references to local upload files the caller does not own.
 * `refs` are the paths the client is trying to set; `existing` are the ones the
 * record already holds (always allowed to stay). Admins and non-local values
 * (external URLs) are not checked.
 */
export async function assertOwnsUploads(
  userId: string,
  isAdmin: boolean,
  refs: unknown,
  existing: unknown = [],
): Promise<void> {
  if (isAdmin || refs == null) return;
  const toList = (v: unknown): string[] =>
    (Array.isArray(v) ? v : [v]).filter((x): x is string => typeof x === 'string' && x.startsWith(UPLOAD_PREFIX));

  const already = new Set(toList(existing));
  const candidates = [...new Set(toList(refs))].filter((p) => !already.has(p));
  if (candidates.length === 0) return;

  const owned = await db('upload_ownership').whereIn('path', candidates).andWhere({ user_id: userId }).select('path');
  if (owned.length !== candidates.length) {
    throw new AppError(400, 'One or more files were not uploaded by you', 'UPLOAD_NOT_OWNED');
  }
}
