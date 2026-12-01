import crypto from 'crypto';
import fs from 'fs';
import path from 'path';
import { Readable } from 'stream';
import { pipeline } from 'stream/promises';
import type { Response } from 'express';
import {
  CopyObjectCommand,
  DeleteObjectCommand,
  GetObjectCommand,
  GetObjectCommandOutput,
  HeadObjectCommand,
  ListObjectsV2Command,
  ListObjectsV2CommandOutput,
  PutObjectCommand,
  S3Client,
} from '@aws-sdk/client-s3';
import { Upload } from '@aws-sdk/lib-storage';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';
import { AppError } from '../../middleware/errorHandler';
import { assertSafeKey, encodeKey, objectMetadata } from './keys';
import { STAGING_BASE } from './paths';
import {
  ObjectEntry,
  ObjectNotFoundError,
  ObjectRef,
  ObjectStat,
  SendOptions,
  StorageDriver,
  StorageScope,
} from './types';

export interface R2Config {
  /** S3 API endpoint, normally https://<account id>.r2.cloudflarestorage.com */
  endpoint: string;
  accessKeyId: string;
  secretAccessKey: string;
  publicBucket: string;
  privateBucket: string;
  /** Custom domain serving the public bucket, without a trailing slash. */
  publicUrl: string;
  /** Cloudflare zone + token used to purge removed objects from the edge cache. Optional. */
  zoneId?: string;
  purgeToken?: string;
  /** Web origins that fetch media with CORS; each has its own cache entry to purge. */
  purgeOrigins: string[];
}

const SIGNED_URL_TTL_SECONDS = 60 * 60;
/** Cloudflare accepts at most this many URLs in one purge request. */
const PURGE_BATCH = 30;

const isMissing = (err: unknown): boolean => {
  const e = err as { name?: string; $metadata?: { httpStatusCode?: number } };
  if (e.name === 'NoSuchBucket') return false;
  return e.name === 'NoSuchKey' || e.name === 'NotFound' || e.$metadata?.httpStatusCode === 404;
};

function unavailable(operation: string, ref: ObjectRef | null, err: unknown): AppError {
  const target = ref ? ` ${ref.scope}/${ref.key}` : '';
  console.error(`[Storage] ${operation}${target} failed:`, err instanceof Error ? `${err.name}: ${err.message}` : err);
  return new AppError(502, 'File storage is unavailable, please try again', 'STORAGE_UNAVAILABLE');
}

/** Cloudflare R2 through its S3 API: one bucket per scope, keys identical to the old folder layout. */
export class R2Driver implements StorageDriver {
  readonly name = 'r2' as const;
  private readonly client: S3Client;

  constructor(private readonly config: R2Config) {
    this.client = new S3Client({
      region: 'auto',
      endpoint: config.endpoint,
      forcePathStyle: true,
      credentials: { accessKeyId: config.accessKeyId, secretAccessKey: config.secretAccessKey },
      // The SDK's newer default checksums are not accepted by every S3-compatible API.
      requestChecksumCalculation: 'WHEN_REQUIRED',
      responseChecksumValidation: 'WHEN_REQUIRED',
    });
  }

  private bucket(scope: StorageScope): string {
    return scope === 'public' ? this.config.publicBucket : this.config.privateBucket;
  }

  private target(ref: ObjectRef): { Bucket: string; Key: string } {
    assertSafeKey(ref.key);
    return { Bucket: this.bucket(ref.scope), Key: ref.key };
  }

  private headers(ref: ObjectRef) {
    const meta = objectMetadata(ref);
    return {
      ContentType: meta.contentType,
      CacheControl: meta.cacheControl,
      ...(meta.contentDisposition ? { ContentDisposition: meta.contentDisposition } : {}),
    };
  }

  private stagedPathOf(ref: ObjectRef): string {
    assertSafeKey(ref.key);
    return path.join(STAGING_BASE, ref.scope, ...ref.key.split('/'));
  }

  stagingPath(ref: ObjectRef): string {
    const filePath = this.stagedPathOf(ref);
    fs.mkdirSync(path.dirname(filePath), { recursive: true });
    return filePath;
  }

  stagingDir(scope: StorageScope, dir: string): string {
    const dirPath = this.stagedPathOf({ scope, key: dir });
    fs.mkdirSync(dirPath, { recursive: true });
    return dirPath;
  }

  async putBuffer(ref: ObjectRef, data: Buffer): Promise<void> {
    const target = this.target(ref);
    try {
      await this.client.send(new PutObjectCommand({ ...target, ...this.headers(ref), Body: data }));
    } catch (err) {
      throw unavailable('upload', ref, err);
    }
  }

  /** Streams a file into the bucket, in parts when it is large. Leaves the file on disk. */
  async uploadFile(ref: ObjectRef, filePath: string, metadata?: Record<string, string>): Promise<void> {
    const target = this.target(ref);
    const body = fs.createReadStream(filePath);
    try {
      await new Upload({
        client: this.client,
        params: { ...target, ...this.headers(ref), Body: body, ...(metadata ? { Metadata: metadata } : {}) },
      }).done();
    } catch (err) {
      throw unavailable('upload', ref, err);
    } finally {
      body.destroy();
    }
  }

  async commitFile(ref: ObjectRef, options: { ifStaged?: boolean } = {}): Promise<void> {
    const staged = this.stagedPathOf(ref);
    if (!fs.existsSync(staged)) {
      if (options.ifStaged) return;
      throw new Error(`Nothing staged for ${ref.scope}/${ref.key}`);
    }
    await this.uploadFile(ref, staged);
    await fs.promises.rm(staged, { force: true });
  }

  async head(ref: ObjectRef): Promise<ObjectStat | null> {
    const target = this.target(ref);
    try {
      const out = await this.client.send(new HeadObjectCommand(target));
      return {
        size: out.ContentLength ?? 0,
        lastModified: out.LastModified ?? new Date(),
        metadata: out.Metadata ?? {},
      };
    } catch (err) {
      if (isMissing(err)) return null;
      throw unavailable('head', ref, err);
    }
  }

  /** `prefix` may be empty to walk a whole bucket (used by the migration script). */
  async list(scope: StorageScope, prefix: string): Promise<ObjectEntry[]> {
    if (prefix) assertSafeKey(prefix.replace(/\/$/, ''));
    const folder = !prefix || prefix.endsWith('/') ? prefix : `${prefix}/`;
    const entries: ObjectEntry[] = [];
    let token: string | undefined;
    try {
      do {
        const page: ListObjectsV2CommandOutput = await this.client.send(
          new ListObjectsV2Command({ Bucket: this.bucket(scope), Prefix: folder, ContinuationToken: token }),
        );
        for (const item of page.Contents ?? []) {
          if (item.Key) entries.push({ key: item.Key, size: item.Size ?? 0, lastModified: item.LastModified ?? new Date() });
        }
        token = page.IsTruncated ? page.NextContinuationToken : undefined;
      } while (token);
    } catch (err) {
      throw unavailable('list', { scope, key: folder }, err);
    }
    return entries;
  }

  private async get(ref: ObjectRef): Promise<GetObjectCommandOutput> {
    const target = this.target(ref);
    try {
      return await this.client.send(new GetObjectCommand(target));
    } catch (err) {
      if (isMissing(err)) throw new ObjectNotFoundError();
      throw unavailable('download', ref, err);
    }
  }

  async read(ref: ObjectRef): Promise<Buffer> {
    const out = await this.get(ref);
    try {
      return Buffer.from(await out.Body!.transformToByteArray());
    } catch (err) {
      throw unavailable('download', ref, err);
    }
  }

  async withLocalFile<T>(ref: ObjectRef, fn: (filePath: string) => Promise<T>): Promise<T> {
    // A file that has not been offloaded yet (a reel source being processed) is used as it is.
    const staged = this.stagedPathOf(ref);
    if (fs.existsSync(staged)) return fn(staged);

    const out = await this.get(ref);
    const dir = path.join(STAGING_BASE, 'downloads');
    await fs.promises.mkdir(dir, { recursive: true });
    // Keeps the extension: ffmpeg and ffprobe use it.
    const temp = path.join(dir, `${crypto.randomUUID()}${path.posix.extname(ref.key)}`);
    try {
      try {
        await pipeline(out.Body as Readable, fs.createWriteStream(temp));
      } catch (err) {
        throw unavailable('download', ref, err);
      }
      return await fn(temp);
    } finally {
      await fs.promises.rm(temp, { force: true }).catch(() => undefined);
    }
  }

  private async remove(ref: ObjectRef): Promise<void> {
    const target = this.target(ref);
    try {
      await this.client.send(new DeleteObjectCommand(target));
    } catch (err) {
      if (!isMissing(err)) throw unavailable('delete', ref, err);
    }
  }

  async delete(ref: ObjectRef): Promise<void> {
    // Synchronous on purpose: the staged copy is gone even if the caller does not wait.
    fs.rmSync(this.stagedPathOf(ref), { force: true });
    await this.remove(ref);
    if (ref.scope === 'public') await this.purge([ref.key]);
  }

  async deletePrefix(scope: StorageScope, prefix: string): Promise<void> {
    const dir = prefix.replace(/\/$/, '');
    fs.rmSync(this.stagedPathOf({ scope, key: dir }), { recursive: true, force: true });
    const entries = await this.list(scope, `${dir}/`);
    for (const entry of entries) await this.remove({ scope, key: entry.key });
    if (scope === 'public') await this.purge(entries.map((e) => e.key));
  }

  async move(from: ObjectRef, to: ObjectRef): Promise<void> {
    const source = this.target(from);
    try {
      await this.client.send(
        new CopyObjectCommand({
          ...this.target(to),
          ...this.headers(to),
          CopySource: `${source.Bucket}/${encodeKey(source.Key)}`,
          MetadataDirective: 'REPLACE',
        }),
      );
    } catch (err) {
      if (isMissing(err)) return;
      throw unavailable('copy', from, err);
    }
    await this.delete(from);
    // The new public address may have been requested (and cached as missing) before.
    if (to.scope === 'public') await this.purge([to.key]);
  }

  async send(res: Response, ref: ObjectRef, options: SendOptions = {}): Promise<void> {
    if (options.stream) {
      const out = await this.get(ref);
      res.setHeader('Content-Type', options.contentType ?? out.ContentType ?? 'application/octet-stream');
      if (out.ContentLength !== undefined) res.setHeader('Content-Length', String(out.ContentLength));
      if (options.contentDisposition) res.setHeader('Content-Disposition', options.contentDisposition);
      if (options.cacheControl) res.setHeader('Cache-Control', options.cacheControl);
      for (const [name, value] of Object.entries(options.headers ?? {})) res.setHeader(name, value);
      try {
        await pipeline(out.Body as Readable, res);
      } catch (err) {
        if (!res.headersSent) throw unavailable('download', ref, err);
        res.destroy();
      }
      return;
    }

    if (!(await this.head(ref))) throw new ObjectNotFoundError();
    const url = await this.signedUrl(ref, options);
    // Short enough that a repeated range request reuses it, never long enough to outlive it.
    res.setHeader('Cache-Control', 'private, max-age=60');
    res.redirect(302, url);
  }

  signedUrl(ref: ObjectRef, options: SendOptions = {}): Promise<string> {
    return getSignedUrl(
      this.client,
      new GetObjectCommand({
        ...this.target(ref),
        ...(options.contentType ? { ResponseContentType: options.contentType } : {}),
        ...(options.contentDisposition ? { ResponseContentDisposition: options.contentDisposition } : {}),
        ...(options.cacheControl ? { ResponseCacheControl: options.cacheControl } : {}),
      }),
      { expiresIn: options.expiresInSeconds ?? SIGNED_URL_TTL_SECONDS },
    );
  }

  publicUrl(key: string): string {
    return `${this.config.publicUrl}/${encodeKey(key)}`;
  }

  /** The media domain (public files) and the S3 endpoint (signed links to private ones). */
  mediaOrigins(): string[] {
    return [...new Set([this.config.publicUrl, this.config.endpoint].map((url) => new URL(url).origin))];
  }

  async check(options: { write?: boolean } = {}): Promise<void> {
    for (const scope of ['public', 'private'] as const) {
      const Bucket = this.bucket(scope);
      try {
        await this.client.send(new ListObjectsV2Command({ Bucket, MaxKeys: 1 }));
      } catch (err) {
        throw unavailable(`access check of bucket "${Bucket}"`, null, err);
      }
      if (options.write === false) continue;
      // A read-only API token can list a bucket, and would only fail at the first upload.
      const probe: ObjectRef = { scope, key: `_healthcheck/${crypto.randomUUID()}.txt` };
      try {
        await this.client.send(new PutObjectCommand({ ...this.target(probe), ...this.headers(probe), Body: 'ok' }));
        await this.client.send(new DeleteObjectCommand(this.target(probe)));
      } catch (err) {
        throw unavailable(
          `write check of bucket "${Bucket}" (the API token needs "Object Read & Write")`,
          null,
          err,
        );
      }
    }
  }

  /** Best effort: a failure is logged, and the object's cache lifetime is the fallback. */
  private async purge(keys: string[]): Promise<void> {
    const { zoneId, purgeToken, purgeOrigins } = this.config;
    if (!zoneId || !purgeToken || !keys.length) return;
    const files = keys.flatMap((key) => {
      const url = this.publicUrl(key);
      return [url, ...purgeOrigins.map((origin) => ({ url, headers: { Origin: origin } }))];
    });
    try {
      for (let i = 0; i < files.length; i += PURGE_BATCH) {
        const response = await fetch(`https://api.cloudflare.com/client/v4/zones/${zoneId}/purge_cache`, {
          method: 'POST',
          headers: { Authorization: `Bearer ${purgeToken}`, 'Content-Type': 'application/json' },
          body: JSON.stringify({ files: files.slice(i, i + PURGE_BATCH) }),
          signal: AbortSignal.timeout(10_000),
        });
        if (!response.ok) console.error(`[Storage] Cache purge failed with HTTP ${response.status}`);
      }
    } catch (err) {
      console.error('[Storage] Cache purge failed:', err instanceof Error ? err.message : err);
    }
  }
}
