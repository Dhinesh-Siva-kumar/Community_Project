import type { Request } from 'express';
import { AppError } from '../../middleware/errorHandler';

/** Route parameter as a non-empty string (replaces `req.params['id'] as string`). */
export function paramId(req: Request, name = 'id'): string {
  const value = req.params[name];
  if (typeof value !== 'string' || value.length === 0) {
    throw new AppError(400, `Missing route parameter: ${name}`, 'INVALID_PARAM');
  }
  return value;
}

/** `?flag=true` style boolean query value; anything but the string "true" is false. */
export function queryFlag(req: Request, name: string): boolean {
  return req.query[name] === 'true';
}
