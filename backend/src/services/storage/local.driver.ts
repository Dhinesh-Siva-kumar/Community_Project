import fs from 'fs';
import path from 'path';
import type { Response } from 'express';
import { assertSafeKey } from './keys';
import { PRIVATE_BASE, UPLOADS_BASE } from './paths';
import {
  ObjectEntry,
  ObjectNotFoundError,
  ObjectRef,
  ObjectStat,
  SendOptions,
  StorageDriver,
  StorageScope,
} from './types';

const rootFor = (scope: StorageScope): string => (scope === 'public' ? UPLOADS_BASE : PRIVATE_BASE);

function filePathFor(scope: StorageScope, key: string): string {
  assertSafeKey(key);
  return path.join(rootFor(scope), ...key.split('/'));
}

const isMissing = (err: unknown): boolean => (err as NodeJS.ErrnoException).code === 'ENOENT';

/** Files on this machine's disk: the behaviour the app has always had. */
export class LocalDriver implements StorageDriver {
  readonly name = 'local' as const;

  private pathOf(ref: ObjectRef): string {
    return filePathFor(ref.scope, ref.key);
  }

  stagingPath(ref: ObjectRef): string {
    const filePath = this.pathOf(ref);
    fs.mkdirSync(path.dirname(filePath), { recursive: true });
    return filePath;
  }

  stagingDir(scope: StorageScope, dir: string): string {
    const dirPath = filePathFor(scope, dir);
    fs.mkdirSync(dirPath, { recursive: true });
    return dirPath;
  }

  async putBuffer(ref: ObjectRef, data: Buffer): Promise<void> {
    await fs.promises.writeFile(this.stagingPath(ref), data);
  }

  /** The staged file already is the stored file. */
  async commitFile(): Promise<void> {}

  async head(ref: ObjectRef): Promise<ObjectStat | null> {
    try {
      const stat = await fs.promises.stat(this.pathOf(ref));
      return stat.isFile() ? { size: stat.size, lastModified: stat.mtime } : null;
    } catch (err) {
      if (isMissing(err)) return null;
      throw err;
    }
  }

  async list(scope: StorageScope, prefix: string): Promise<ObjectEntry[]> {
    const dir = prefix.replace(/\/$/, '');
    let children: fs.Dirent[];
    try {
      children = await fs.promises.readdir(filePathFor(scope, dir), { withFileTypes: true });
    } catch (err) {
      if (isMissing(err)) return [];
      throw err;
    }
    const entries: ObjectEntry[] = [];
    for (const child of children) {
      if (child.name.startsWith('.')) continue;
      const key = `${dir}/${child.name}`;
      if (child.isDirectory()) {
        entries.push(...(await this.list(scope, key)));
        continue;
      }
      const stat = await this.head({ scope, key }); // null if it vanished meanwhile
      if (stat) entries.push({ key, size: stat.size, lastModified: stat.lastModified });
    }
    return entries;
  }

  async read(ref: ObjectRef): Promise<Buffer> {
    try {
      return await fs.promises.readFile(this.pathOf(ref));
    } catch (err) {
      if (isMissing(err)) throw new ObjectNotFoundError();
      throw err;
    }
  }

  async withLocalFile<T>(ref: ObjectRef, fn: (filePath: string) => Promise<T>): Promise<T> {
    if (!(await this.head(ref))) throw new ObjectNotFoundError();
    return fn(this.pathOf(ref));
  }

  /** Best effort. The unlink happens before the first await, so callers need not wait for it. */
  async delete(ref: ObjectRef): Promise<void> {
    try {
      fs.rmSync(this.pathOf(ref), { force: true });
    } catch {
      // best-effort cleanup
    }
  }

  async deletePrefix(scope: StorageScope, prefix: string): Promise<void> {
    await fs.promises
      .rm(filePathFor(scope, prefix.replace(/\/$/, '')), { recursive: true, force: true })
      .catch(() => undefined);
  }

  async move(from: ObjectRef, to: ObjectRef): Promise<void> {
    const source = this.pathOf(from);
    if (!fs.existsSync(source)) return;
    const target = this.stagingPath(to);
    try {
      await fs.promises.rename(source, target);
    } catch (err) {
      // The public and private roots may be on different volumes.
      if ((err as NodeJS.ErrnoException).code !== 'EXDEV') throw err;
      await fs.promises.copyFile(source, target);
      await fs.promises.unlink(source);
    }
  }

  async send(res: Response, ref: ObjectRef, options: SendOptions = {}): Promise<void> {
    if (!(await this.head(ref))) throw new ObjectNotFoundError();
    if (options.contentType) res.setHeader('Content-Type', options.contentType);
    if (options.contentDisposition) res.setHeader('Content-Disposition', options.contentDisposition);
    if (options.cacheControl) res.setHeader('Cache-Control', options.cacheControl);
    for (const [name, value] of Object.entries(options.headers ?? {})) res.setHeader(name, value);
    await new Promise<void>((resolve, reject) => {
      // sendFile honours Range requests, which is what lets video players seek.
      res.sendFile(this.pathOf(ref), { acceptRanges: true, dotfiles: 'deny' }, (err) => {
        // Once headers are out (usually the client hung up) there is nothing left to answer.
        if (err && !res.headersSent) reject(new ObjectNotFoundError());
        else resolve();
      });
    });
  }

  publicUrl(_key: string): string | null {
    return null;
  }

  mediaOrigins(): string[] {
    return [];
  }

  async check(): Promise<void> {}
}
