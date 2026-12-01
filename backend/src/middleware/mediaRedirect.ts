import type { RequestHandler } from 'express';
import { isSafeKey } from '../services/storage/keys';
import type { StorageDriver } from '../services/storage/types';

/** How long a client may remember where an upload lives. */
const REDIRECT_MAX_AGE_SECONDS = 24 * 60 * 60;

/**
 * Mounted at /uploads when files live in object storage: the database keeps storing
 * `/uploads/<key>`, and each request is sent on to the same key on the media domain.
 * Old shared links and installed apps keep working unchanged.
 */
export function redirectToMedia(driver: StorageDriver): RequestHandler {
  return (req, res, next) => {
    if (req.method !== 'GET' && req.method !== 'HEAD') {
      next();
      return;
    }
    let key: string;
    try {
      key = decodeURIComponent(req.path.slice(1));
    } catch {
      key = '';
    }
    const url = isSafeKey(key) ? driver.publicUrl(key) : null;
    if (!url) {
      res.status(404).json({ message: 'Not found' });
      return;
    }
    res.setHeader('Cache-Control', `public, max-age=${REDIRECT_MAX_AGE_SECONDS}`);
    res.redirect(302, url);
  };
}
