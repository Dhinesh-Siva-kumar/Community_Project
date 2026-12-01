import path from 'path';
import { INLINE_SAFE_EXTENSIONS } from '../../middleware/cacheHeaders';
import type { ObjectRef } from './types';

/** How public objects are referenced in the database and by the clients. */
export const PUBLIC_PATH_PREFIX = '/uploads/';

const CONTROL_CHARS = /[\u0000-\u001f\u007f]/;

/**
 * A key is a relative, forward-slash path with no `.`/`..`/hidden segments, so it can
 * never leave its root on disk and never name something surprising in a bucket.
 */
export function isSafeKey(key: unknown): key is string {
  if (typeof key !== 'string' || !key || key.length > 512) return false;
  if (key.includes('\\') || CONTROL_CHARS.test(key)) return false;
  return key.split('/').every((segment) => segment !== '' && !segment.startsWith('.'));
}

export function assertSafeKey(key: string): void {
  if (!isSafeKey(key)) throw new Error(`Unsafe storage key: ${JSON.stringify(key)}`);
}

/** `/uploads/<key>` -> the public object it names; null for anything else (external URLs, traversal). */
export function publicRefFromPath(storedPath: unknown): ObjectRef | null {
  if (typeof storedPath !== 'string' || !storedPath.startsWith(PUBLIC_PATH_PREFIX)) return null;
  const key = path.posix.normalize(storedPath.slice(PUBLIC_PATH_PREFIX.length));
  return isSafeKey(key) ? { scope: 'public', key } : null;
}

export const encodeKey = (key: string): string => key.split('/').map(encodeURIComponent).join('/');

const CONTENT_TYPES: Record<string, string> = {
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.gif': 'image/gif',
  '.webp': 'image/webp',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.mp4': 'video/mp4',
  '.webm': 'video/webm',
  '.mov': 'video/quicktime',
  '.mp3': 'audio/mpeg',
  '.m4a': 'audio/mp4',
  '.aac': 'audio/aac',
  '.wav': 'audio/wav',
  '.ogg': 'audio/ogg',
  '.pdf': 'application/pdf',
  '.doc': 'application/msword',
  '.docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  '.xls': 'application/vnd.ms-excel',
  '.xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  '.ppt': 'application/vnd.ms-powerpoint',
  '.pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  '.txt': 'text/plain; charset=utf-8',
  '.csv': 'text/csv; charset=utf-8',
  '.zip': 'application/zip',
  '.json': 'application/json',
};

export interface ObjectMetadata {
  contentType: string;
  cacheControl: string;
  contentDisposition?: string;
}

/**
 * Headers stored with an object in the bucket, mirroring what the /uploads route sends
 * (middleware/cacheHeaders.ts). Reels get a short cache lifetime because a published
 * reel can be hidden again.
 */
export function objectMetadata(ref: ObjectRef): ObjectMetadata {
  const ext = path.posix.extname(ref.key).toLowerCase();
  const contentType = CONTENT_TYPES[ext] ?? 'application/octet-stream';
  if (ref.scope === 'private') return { contentType, cacheControl: 'private, max-age=300' };
  return {
    contentType,
    cacheControl: ref.key.startsWith('reels/') ? 'public, max-age=3600' : 'public, max-age=2592000, immutable',
    ...(INLINE_SAFE_EXTENSIONS.has(ext) ? {} : { contentDisposition: 'attachment' }),
  };
}
