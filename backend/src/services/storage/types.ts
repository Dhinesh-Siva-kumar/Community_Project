import type { Response } from 'express';
import { AppError } from '../../middleware/errorHandler';

/** `public` objects are world-readable under /uploads; `private` ones are only reachable through the API. */
export type StorageScope = 'public' | 'private';

export interface ObjectRef {
  scope: StorageScope;
  /** Path inside the scope, with forward slashes, e.g. `posts/<uuid>.jpg` or `chat/<uuid>.mp4`. */
  key: string;
}

export interface ObjectStat {
  size: number;
  lastModified: Date;
  /** User metadata stored with the object (R2 only). */
  metadata?: Record<string, string>;
}

export interface ObjectEntry {
  key: string;
  size: number;
  lastModified: Date;
}

export interface SendOptions {
  contentType?: string;
  contentDisposition?: string;
  cacheControl?: string;
  /** Extra response headers, applied when this process serves the bytes itself. */
  headers?: Record<string, string>;
  /** Lifetime of a signed link, when the driver answers with a redirect. */
  expiresInSeconds?: number;
  /** Always send the bytes through the API, never redirect to the bucket. */
  stream?: boolean;
}

export class ObjectNotFoundError extends AppError {
  constructor() {
    super(404, 'File not found', 'FILE_NOT_FOUND');
    this.name = 'ObjectNotFoundError';
    Object.setPrototypeOf(this, ObjectNotFoundError.prototype);
  }
}

export interface StorageDriver {
  readonly name: 'local' | 'r2';

  /**
   * Where on this machine a file for `ref` is written before commitFile(). Creates the
   * parent folder. For the local driver this already is the file's final location.
   */
  stagingPath(ref: ObjectRef): string;
  /** stagingPath() for a folder, for uploaders that choose the file name themselves. */
  stagingDir(scope: StorageScope, dir: string): string;

  putBuffer(ref: ObjectRef, data: Buffer): Promise<void>;
  /**
   * Stores the file waiting at stagingPath(ref) and removes the staged copy.
   * `ifStaged` makes a missing staged file a no-op instead of an error.
   */
  commitFile(ref: ObjectRef, options?: { ifStaged?: boolean }): Promise<void>;

  /** Null when the object is not stored. */
  head(ref: ObjectRef): Promise<ObjectStat | null>;
  /** Every object under a folder prefix (`chat/`), at any depth. */
  list(scope: StorageScope, prefix: string): Promise<ObjectEntry[]>;
  read(ref: ObjectRef): Promise<Buffer>;
  /** Runs `fn` with a path to the file on this machine, downloading it first if needed. */
  withLocalFile<T>(ref: ObjectRef, fn: (filePath: string) => Promise<T>): Promise<T>;

  /** Removes the object and any staged copy. A missing object is not an error. */
  delete(ref: ObjectRef): Promise<void>;
  deletePrefix(scope: StorageScope, prefix: string): Promise<void>;
  /** Does nothing when `from` does not exist, so a repeated move is harmless. */
  move(from: ObjectRef, to: ObjectRef): Promise<void>;

  /** Answers a request with the object. Rejects with ObjectNotFoundError before anything is sent. */
  send(res: Response, ref: ObjectRef, options?: SendOptions): Promise<void>;

  /** Absolute URL of a public object, or null when this process serves it under /uploads. */
  publicUrl(key: string): string | null;
  /** Other web origins the browser loads files from (for the Content-Security-Policy). */
  mediaOrigins(): string[];
  /**
   * Fails fast when the backing store cannot be used. Unless `write` is false, it also
   * proves that files can be written and removed.
   */
  check(options?: { write?: boolean }): Promise<void>;
}
