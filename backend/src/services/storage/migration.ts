import crypto from 'crypto';
import fs from 'fs';
import path from 'path';
import { pipeline } from 'stream/promises';
import { isSafeKey } from './keys';
import { PRIVATE_BASE, UPLOADS_BASE } from './paths';
import type { R2Driver } from './r2.driver';
import type { ObjectRef, StorageScope } from './types';

/** Copies the on-disk upload folders into the R2 buckets and checks the result. */

export interface LocalFile {
  ref: ObjectRef;
  filePath: string;
  size: number;
}

export interface MigrationOptions {
  /** Without this nothing is written to or removed from the buckets. */
  confirm: boolean;
  /** Also remove bucket objects that no longer exist on disk. */
  prune: boolean;
  concurrency?: number;
  log?: (line: string) => void;
}

export interface MigrationResult {
  files: number;
  bytes: number;
  uploaded: string[];
  unchanged: number;
  pruned: string[];
  failed: Array<{ object: string; error: string }>;
}

export interface VerifyResult {
  files: number;
  /** On disk but not in the bucket. */
  missing: string[];
  /** In both, with different content. */
  different: string[];
  /** In a bucket but not on disk. */
  extra: string[];
}

const label = (ref: ObjectRef): string => `${ref.scope}/${ref.key}`;

/** Video preview frames waiting for their message; they are never stored. */
const isTransient = (ref: ObjectRef): boolean => ref.scope === 'private' && /^chat\/.+-thumb\.jpg$/.test(ref.key);

async function walk(scope: StorageScope, root: string, prefix: string, out: LocalFile[]): Promise<void> {
  let children: fs.Dirent[];
  try {
    children = await fs.promises.readdir(path.join(root, prefix), { withFileTypes: true });
  } catch (err) {
    if ((err as NodeJS.ErrnoException).code === 'ENOENT') return;
    throw err;
  }
  for (const child of children) {
    if (child.name.startsWith('.')) continue; // .gitkeep and the like
    const key = prefix ? `${prefix}/${child.name}` : child.name;
    if (child.isDirectory()) {
      await walk(scope, root, key, out);
    } else if (child.isFile()) {
      const ref: ObjectRef = { scope, key };
      if (isTransient(ref)) continue;
      const filePath = path.join(root, key);
      out.push({ ref, filePath, size: (await fs.promises.stat(filePath)).size });
    }
  }
}

/** Every file the app has stored on this machine, as the object it becomes. */
export async function listLocalFiles(): Promise<LocalFile[]> {
  const out: LocalFile[] = [];
  await walk('public', UPLOADS_BASE, '', out);
  await walk('private', PRIVATE_BASE, '', out);
  return out;
}

async function sha256(filePath: string): Promise<string> {
  const hash = crypto.createHash('sha256');
  await pipeline(fs.createReadStream(filePath), hash);
  return hash.digest('hex');
}

async function inParallel<T>(items: T[], limit: number, work: (item: T) => Promise<void>): Promise<void> {
  let next = 0;
  const worker = async (): Promise<void> => {
    while (next < items.length) await work(items[next++]!);
  };
  await Promise.all(Array.from({ length: Math.max(1, Math.min(limit, items.length)) }, worker));
}

async function remoteKeys(driver: R2Driver): Promise<ObjectRef[]> {
  const out: ObjectRef[] = [];
  for (const scope of ['public', 'private'] as const) {
    for (const entry of await driver.list(scope, '')) out.push({ scope, key: entry.key });
  }
  return out;
}

/**
 * Uploads every local file that is not already stored with the same content. Safe to
 * repeat, and never changes or removes a local file.
 */
export async function migrate(driver: R2Driver, options: MigrationOptions): Promise<MigrationResult> {
  const log = options.log ?? (() => undefined);
  const files = await listLocalFiles();
  const result: MigrationResult = {
    files: files.length,
    bytes: files.reduce((sum, f) => sum + f.size, 0),
    uploaded: [],
    unchanged: 0,
    pruned: [],
    failed: [],
  };

  let done = 0;
  await inParallel(files, options.concurrency ?? 8, async (file) => {
    try {
      if (!isSafeKey(file.ref.key)) throw new Error('file name cannot be used as an object key');
      const hash = await sha256(file.filePath);
      const stored = await driver.head(file.ref);
      if (stored && stored.size === file.size && stored.metadata?.['sha256'] === hash) {
        result.unchanged++;
      } else {
        if (options.confirm) await driver.uploadFile(file.ref, file.filePath, { sha256: hash });
        result.uploaded.push(label(file.ref));
      }
    } catch (err) {
      result.failed.push({ object: label(file.ref), error: err instanceof Error ? err.message : String(err) });
    }
    if (++done % 100 === 0) log(`  ${done}/${files.length} files checked`);
  });

  if (!options.prune) return result;
  if (result.failed.length) {
    log('Skipping the clean-up of removed files because some files failed.');
    return result;
  }

  const onDisk = new Set(files.map((f) => label(f.ref)));
  const stale = (await remoteKeys(driver)).filter((ref) => !onDisk.has(label(ref)));
  // An empty folder next to a filled bucket means a wrong UPLOADS_PATH, not mass deletion.
  for (const scope of new Set(stale.map((ref) => ref.scope))) {
    if (!files.some((f) => f.ref.scope === scope)) {
      throw new Error(`Refusing to prune: no local ${scope} files were found, but the ${scope} bucket has objects`);
    }
  }
  await inParallel(stale, options.concurrency ?? 8, async (ref) => {
    try {
      if (options.confirm) await driver.delete(ref);
      result.pruned.push(label(ref));
    } catch (err) {
      result.failed.push({ object: label(ref), error: err instanceof Error ? err.message : String(err) });
    }
  });
  return result;
}

/** Compares disk and buckets in both directions. Reads only. */
export async function verify(driver: R2Driver, concurrency = 8): Promise<VerifyResult> {
  const files = await listLocalFiles();
  const result: VerifyResult = { files: files.length, missing: [], different: [], extra: [] };

  await inParallel(files, concurrency, async (file) => {
    const stored = await driver.head(file.ref);
    if (!stored) {
      result.missing.push(label(file.ref));
      return;
    }
    // Objects written by the app itself carry no checksum; their size is compared.
    const expected = stored.metadata?.['sha256'];
    if (stored.size !== file.size || (expected && expected !== (await sha256(file.filePath)))) {
      result.different.push(label(file.ref));
    }
  });

  const onDisk = new Set(files.map((f) => label(f.ref)));
  result.extra = (await remoteKeys(driver)).map(label).filter((name) => !onDisk.has(name));
  return result;
}
