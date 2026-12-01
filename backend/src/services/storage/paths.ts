import path from 'path';
import { env } from '../../config/env';

/**
 * The folders this process reads and writes on its own disk.
 *
 * With STORAGE_DRIVER=local, UPLOADS_BASE (public) and PRIVATE_BASE are where files live.
 * With STORAGE_DRIVER=r2 they are left untouched (the migration script reads them) and
 * STAGING_BASE is the only work area: files wait there until they are in the bucket.
 *
 * `path.resolve()` returns an absolute input unchanged, so pointing UPLOADS_PATH at an
 * absolute, persistent path "just works"; the other two folders sit next to it.
 */
export const UPLOADS_BASE = path.resolve(env.UPLOADS_PATH);

const DATA_ROOT = path.dirname(UPLOADS_BASE);

export const PRIVATE_BASE = path.join(DATA_ROOT, 'private-uploads');
export const STAGING_BASE = path.join(DATA_ROOT, 'tmp-uploads');
