import { Request, Response, NextFunction } from 'express';
import { ZodError } from 'zod';
import { MulterError } from 'multer';
import { v4 as uuidv4 } from 'uuid';
import { env } from '../config/env';

export class AppError extends Error {
  constructor(
    public readonly statusCode: number,
    message: string,
    public readonly code?: string,
  ) {
    super(message);
    this.name = 'AppError';
    Object.setPrototypeOf(this, AppError.prototype);
  }
}

export function errorHandler(
  err: unknown,
  _req: Request,
  res: Response,
  // eslint-disable-next-line @typescript-eslint/no-unused-vars
  _next: NextFunction,
): void {
  const requestId = uuidv4();
  res.setHeader('X-Request-ID', requestId);

  if (err instanceof ZodError) {
    res.status(400).json({
      statusCode: 400,
      error: 'Validation Error',
      // `code` lets the client show a translated message; `fields` still
      // carries the per-field English detail for forms that surface it.
      code: 'VALIDATION_ERROR',
      fields: err.flatten().fieldErrors,
      requestId,
    });
    return;
  }

  if (err instanceof AppError) {
    const body: Record<string, unknown> = {
      statusCode: err.statusCode,
      message: err.message,
      requestId,
    };
    if (err.code) body['code'] = err.code;
    res.status(err.statusCode).json(body);
    return;
  }

  if (err instanceof MulterError) {
    res.status(400).json({
      statusCode: 400,
      error: 'File Upload Error',
      // Multer's own messages are English-only, so hand the client a code it
      // can translate; `message` remains for logs and non-UI consumers.
      code: `UPLOAD_${err.code}`,
      message: err.message,
      requestId,
    });
    return;
  }

  // body-parser failures (malformed JSON, payload too large, bad charset) carry
  // a 4xx `status`; answer them as client errors instead of a 500.
  const parserStatus = (err as { status?: unknown; type?: unknown } | null)?.status;
  const parserType = (err as { type?: unknown } | null)?.type;
  if (typeof parserStatus === 'number' && parserStatus >= 400 && parserStatus < 500 && typeof parserType === 'string') {
    res.status(parserStatus).json({
      statusCode: parserStatus,
      message: parserStatus === 413 ? 'Request body too large' : 'Invalid request body',
      code: parserStatus === 413 ? 'PAYLOAD_TOO_LARGE' : 'INVALID_REQUEST_BODY',
      requestId,
    });
    return;
  }

  const isDev = env.NODE_ENV === 'development';
  const stack = isDev && err instanceof Error ? err.stack : undefined;

  if (isDev && err instanceof Error) {
    console.error('[ERROR]', err.stack);
  } else {
    console.error('[ERROR]', err);
  }

  res.status(500).json({
    statusCode: 500,
    message: 'Internal server error',
    ...(stack ? { stack } : {}),
    requestId,
  });
}
