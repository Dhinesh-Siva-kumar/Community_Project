import { TEST_ROOT } from './setup-env-storage';
import test, { after, before, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'fs';
import path from 'path';
import http from 'http';
import type { AddressInfo } from 'net';
import express from 'express';

import {
  LocalDriver,
  ObjectNotFoundError,
  ObjectRef,
  PRIVATE_BASE,
  R2Driver,
  STAGING_BASE,
  UPLOADS_BASE,
  objectMetadata,
  publicRefFromPath,
} from '../src/services/storage';
import { migrate, verify } from '../src/services/storage/migration';
import { redirectToMedia } from '../src/middleware/mediaRedirect';
import { errorHandler, AppError } from '../src/middleware/errorHandler';
import { sweepStagedFiles } from '../src/services/storage-sweeper.service';
import { startFakeS3, FakeS3 } from './fake-s3';

const pub = (key: string): ObjectRef => ({ scope: 'public', key });
const priv = (key: string): ObjectRef => ({ scope: 'private', key });

let s3: FakeS3;
let r2: R2Driver;
const servers: http.Server[] = [];

function makeDriver(endpoint: string): R2Driver {
  return new R2Driver({
    endpoint,
    accessKeyId: 'test-key',
    secretAccessKey: 'test-secret',
    publicBucket: 'pub',
    privateBucket: 'priv',
    publicUrl: 'https://media.example.test',
    purgeOrigins: [],
  });
}

async function serve(app: express.Express): Promise<string> {
  const server = app.listen(0, '127.0.0.1');
  servers.push(server);
  await new Promise((resolve) => server.once('listening', resolve));
  return `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
}

function writeFile(filePath: string, content: string | Buffer): void {
  fs.mkdirSync(path.dirname(filePath), { recursive: true });
  fs.writeFileSync(filePath, content);
}

before(async () => {
  s3 = await startFakeS3();
  r2 = makeDriver(s3.url);
});

beforeEach(() => {
  s3.objects.clear();
  s3.requests.length = 0;
  s3.denyAll = false;
  s3.denyWrites = false;
  for (const dir of [UPLOADS_BASE, PRIVATE_BASE, STAGING_BASE]) fs.rmSync(dir, { recursive: true, force: true });
});

after(async () => {
  for (const server of servers) { server.closeAllConnections(); server.close(); }
  await s3.close();
  fs.rmSync(TEST_ROOT, { recursive: true, force: true });
});

// ── keys and metadata ────────────────────────────────────────────────────
test('stored paths map to safe keys only', () => {
  assert.deepEqual(publicRefFromPath('/uploads/posts/a.jpg'), pub('posts/a.jpg'));
  assert.deepEqual(publicRefFromPath('/uploads/legacy.png'), pub('legacy.png'));
  for (const bad of [
    '/uploads/../private-uploads/x', '/uploads/posts/../../x', '/uploads//etc/passwd', '/uploads/',
    '/uploads/.env', '/uploads/a\\b', 'https://cdn.example.com/uploads/a.png', 'chat-private/a.mp4', 42,
  ]) {
    assert.equal(publicRefFromPath(bad), null, String(bad));
  }
});

test('object metadata mirrors the /uploads headers', () => {
  assert.deepEqual(objectMetadata(pub('posts/a.jpg')), {
    contentType: 'image/jpeg', cacheControl: 'public, max-age=2592000, immutable',
  });
  assert.equal(objectMetadata(pub('x/evil.svg')).contentDisposition, 'attachment');
  assert.equal(objectMetadata(pub('x/evil.html')).contentDisposition, 'attachment');
  assert.equal(objectMetadata(pub('reels/a.mp4')).cacheControl, 'public, max-age=3600');
  assert.equal(objectMetadata(priv('chat/a.pdf')).cacheControl, 'private, max-age=300');
});

// ── local driver ─────────────────────────────────────────────────────────
test('local driver keeps files where the app always kept them', async () => {
  const local = new LocalDriver();
  await local.putBuffer(priv('reels/media/a.mp4'), Buffer.from('video'));
  assert.ok(fs.existsSync(path.join(PRIVATE_BASE, 'reels', 'media', 'a.mp4')));
  assert.equal((await local.head(priv('reels/media/a.mp4')))?.size, 5);

  await local.move(priv('reels/media/a.mp4'), pub('reels/a.mp4'));
  await local.move(priv('reels/media/a.mp4'), pub('reels/a.mp4')); // repeating is harmless
  assert.ok(fs.existsSync(path.join(UPLOADS_BASE, 'reels', 'a.mp4')));
  assert.deepEqual((await local.list('public', 'reels/')).map((e) => e.key), ['reels/a.mp4']);

  await local.commitFile();
  await local.delete(pub('reels/a.mp4'));
  assert.equal(await local.head(pub('reels/a.mp4')), null);
  await assert.rejects(local.withLocalFile(pub('reels/a.mp4'), async () => 1), ObjectNotFoundError);
});

// ── R2 driver ────────────────────────────────────────────────────────────
test('R2: upload, read back, list across pages, delete', async () => {
  for (const name of ['a', 'b', 'c']) await r2.putBuffer(pub(`posts/${name}.jpg`), Buffer.from(name));
  const stored = s3.objects.get('pub/posts/a.jpg')!;
  assert.equal(stored.body.toString(), 'a');
  assert.equal(stored.headers['content-type'], 'image/jpeg');
  assert.equal(stored.headers['cache-control'], 'public, max-age=2592000, immutable');

  assert.deepEqual((await r2.list('public', 'posts/')).map((e) => e.key), ['posts/a.jpg', 'posts/b.jpg', 'posts/c.jpg']);
  assert.equal((await r2.head(pub('posts/a.jpg')))?.size, 1);
  assert.equal(await r2.head(pub('posts/missing.jpg')), null);
  assert.equal((await r2.read(pub('posts/b.jpg'))).toString(), 'b');
  await assert.rejects(r2.read(pub('posts/missing.jpg')), ObjectNotFoundError);

  await r2.delete(pub('posts/a.jpg'));
  await r2.delete(pub('posts/a.jpg')); // already gone: not an error
  assert.equal(s3.objects.has('pub/posts/a.jpg'), false);
  await r2.deletePrefix('public', 'posts/');
  assert.equal(s3.objects.size, 0);
});

test('R2: a staged file is uploaded on commit, in parts when large', async () => {
  const ref = priv('reels/source/big.mp4');
  const content = Buffer.alloc(12 * 1024 * 1024, 7);
  content.write('start');
  content.write('end', content.length - 3);
  writeFile(r2.stagingPath(ref), content);

  // Not uploaded yet: the staged copy is what processing reads.
  assert.equal(await r2.withLocalFile(ref, async (p) => p), r2.stagingPath(ref));

  await r2.commitFile(ref);
  assert.ok(s3.requests.some((r) => r.includes('partNumber=3')), 'sent in parts');
  assert.ok(s3.objects.get('priv/reels/source/big.mp4')!.body.equals(content));
  assert.equal(fs.existsSync(r2.stagingPath(ref)), false);

  let temp = '';
  await r2.withLocalFile(ref, async (p) => {
    temp = p;
    assert.ok(p.endsWith('.mp4'));
    assert.ok(fs.readFileSync(p).equals(content));
  });
  assert.equal(fs.existsSync(temp), false, 'the downloaded copy is removed');

  await r2.commitFile(ref, { ifStaged: true }); // nothing staged: fine when asked for
  await assert.rejects(r2.commitFile(ref), /Nothing staged/);
});

test('R2: move copies between buckets with the destination headers', async () => {
  await r2.putBuffer(priv('reels/media/r.mp4'), Buffer.from('reel'));
  await r2.move(priv('reels/media/r.mp4'), pub('reels/r.mp4'));
  assert.equal(s3.objects.has('priv/reels/media/r.mp4'), false);
  assert.equal(s3.objects.get('pub/reels/r.mp4')!.headers['cache-control'], 'public, max-age=3600');
  await r2.move(priv('reels/media/r.mp4'), pub('reels/r.mp4')); // source gone: harmless
  assert.ok(s3.objects.has('pub/reels/r.mp4'));
});

test('R2: private files answer with a signed link or are streamed', async () => {
  await r2.putBuffer(priv('chat/doc.pdf'), Buffer.from('%PDF-secret'));
  const app = express();
  app.get('/redirect', (_req, res, next) => {
    r2.send(res, priv('chat/doc.pdf'), { contentDisposition: 'attachment; filename="a b.pdf"', expiresInSeconds: 120 }).catch(next);
  });
  app.get('/stream', (_req, res, next) => {
    r2.send(res, priv('chat/doc.pdf'), { stream: true, contentType: 'application/pdf', cacheControl: 'private, no-store' }).catch(next);
  });
  app.get('/missing', (_req, res, next) => { r2.send(res, priv('chat/none.pdf')).catch(next); });
  app.use(errorHandler);
  const base = await serve(app);

  const redirect = await fetch(`${base}/redirect`, { redirect: 'manual' });
  assert.equal(redirect.status, 302);
  const location = new URL(redirect.headers.get('location')!);
  assert.equal(location.pathname, '/priv/chat/doc.pdf');
  assert.equal(location.searchParams.get('X-Amz-Expires'), '120');
  assert.ok(location.searchParams.get('X-Amz-Signature'));
  assert.equal(location.searchParams.get('response-content-disposition'), 'attachment; filename="a b.pdf"');

  const stream = await fetch(`${base}/stream`);
  assert.equal(stream.status, 200);
  assert.equal(stream.headers.get('content-type'), 'application/pdf');
  assert.equal(stream.headers.get('cache-control'), 'private, no-store');
  assert.equal(await stream.text(), '%PDF-secret');

  assert.equal((await fetch(`${base}/missing`)).status, 404);
});

test('R2: a storage failure surfaces as 502 STORAGE_UNAVAILABLE', async () => {
  s3.denyAll = true;
  const is502 = (err: unknown) => (err as AppError).statusCode === 502 && (err as AppError).code === 'STORAGE_UNAVAILABLE';
  const original = console.error;
  console.error = () => undefined;
  try {
    await assert.rejects(r2.putBuffer(pub('posts/a.jpg'), Buffer.from('a')), is502);
    await assert.rejects(r2.head(pub('posts/a.jpg')), is502);
    await assert.rejects(r2.check(), is502);
    const ref = pub('videos/v.mp4');
    writeFile(r2.stagingPath(ref), 'v');
    await assert.rejects(r2.commitFile(ref), is502);
    assert.ok(fs.existsSync(r2.stagingPath(ref)), 'kept for the caller to clean up or retry');
  } finally {
    console.error = original;
  }
});

test('R2: the start-up check proves both buckets are writable and leaves nothing behind', async () => {
  await r2.check();
  assert.equal(s3.requests.filter((r) => r.startsWith('PUT pub/_healthcheck/')).length, 1);
  assert.equal(s3.requests.filter((r) => r.startsWith('PUT priv/_healthcheck/')).length, 1);
  assert.equal(s3.objects.size, 0);

  s3.denyWrites = true; // a read-only API token
  const original = console.error;
  console.error = () => undefined;
  try {
    await assert.rejects(r2.check(), (err: unknown) => (err as AppError).code === 'STORAGE_UNAVAILABLE');
  } finally {
    console.error = original;
  }

  s3.requests.length = 0;
  await r2.check({ write: false }); // dry runs and --verify need no write access
  assert.ok(s3.requests.every((r) => r.startsWith('GET ')));
});

// ── /uploads redirect ────────────────────────────────────────────────────
test('/uploads redirects safe keys to the media domain and nothing else', async () => {
  const app = express();
  app.use('/uploads', redirectToMedia(r2));
  const base = await serve(app);

  const ok = await fetch(`${base}/uploads/posts/a%20b.jpg?x=1`, { redirect: 'manual' });
  assert.equal(ok.status, 302);
  assert.equal(ok.headers.get('location'), 'https://media.example.test/posts/a%20b.jpg');
  assert.equal(ok.headers.get('cache-control'), 'public, max-age=86400');

  for (const bad of ['/uploads/%2e%2e%2fsecret', '/uploads/.env', '/uploads/%E0%A4%A', '/uploads/']) {
    assert.equal((await fetch(`${base}${bad}`, { redirect: 'manual' })).status, 404, bad);
  }
});

// ── migration ────────────────────────────────────────────────────────────
function seedDisk(): void {
  writeFile(path.join(UPLOADS_BASE, 'legacy.jpg'), 'legacy');
  writeFile(path.join(UPLOADS_BASE, 'posts', '.gitkeep'), '');
  writeFile(path.join(UPLOADS_BASE, 'reels', 'public.mp4'), 'public reel');
  writeFile(path.join(PRIVATE_BASE, 'student-verification', 'u1', 'id.pdf'), '%PDF-');
  writeFile(path.join(PRIVATE_BASE, 'chat', 'v.mp4'), 'chat video');
  writeFile(path.join(PRIVATE_BASE, 'chat', 'v-thumb.jpg'), 'waiting preview');
}

const EXPECTED = ['priv/chat/v.mp4', 'priv/student-verification/u1/id.pdf', 'pub/legacy.jpg', 'pub/reels/public.mp4'];

test('migration: dry run writes nothing; a confirmed run copies once', async () => {
  seedDisk();
  const dry = await migrate(r2, { confirm: false, prune: false });
  assert.equal(dry.uploaded.length, 4);
  assert.equal(s3.objects.size, 0);

  const first = await migrate(r2, { confirm: true, prune: false });
  assert.deepEqual(first.failed, []);
  assert.deepEqual([...s3.objects.keys()].sort(), EXPECTED);
  assert.ok(s3.objects.get('pub/legacy.jpg')!.headers['x-amz-meta-sha256']);

  const second = await migrate(r2, { confirm: true, prune: false });
  assert.equal(second.uploaded.length, 0);
  assert.equal(second.unchanged, 4);

  writeFile(path.join(UPLOADS_BASE, 'legacy.jpg'), 'LEGACY'); // same size, new content
  assert.deepEqual((await migrate(r2, { confirm: true, prune: false })).uploaded, ['public/legacy.jpg']);
  assert.equal(fs.readFileSync(path.join(UPLOADS_BASE, 'legacy.jpg'), 'utf8'), 'LEGACY', 'local files are untouched');
});

test('migration: verify reports drift and prune removes what left the disk', async () => {
  seedDisk();
  await migrate(r2, { confirm: true, prune: false });
  assert.deepEqual(await verify(r2), { files: 4, missing: [], different: [], extra: [] });

  // A reel hidden after the bulk copy moves from the public folder to the private one.
  fs.mkdirSync(path.join(PRIVATE_BASE, 'reels', 'media'), { recursive: true });
  fs.renameSync(path.join(UPLOADS_BASE, 'reels', 'public.mp4'), path.join(PRIVATE_BASE, 'reels', 'media', 'public.mp4'));
  const drift = await verify(r2);
  assert.deepEqual(drift.missing, ['private/reels/media/public.mp4']);
  assert.deepEqual(drift.extra, ['public/reels/public.mp4']);

  const preview = await migrate(r2, { confirm: false, prune: true });
  assert.deepEqual(preview.pruned, ['public/reels/public.mp4']);
  assert.ok(s3.objects.has('pub/reels/public.mp4'), 'dry run removes nothing');

  await migrate(r2, { confirm: true, prune: true });
  assert.equal(s3.objects.has('pub/reels/public.mp4'), false);
  assert.deepEqual(await verify(r2), { files: 4, missing: [], different: [], extra: [] });
});

test('migration: prune refuses when a local folder is empty but its bucket is not', async () => {
  seedDisk();
  await migrate(r2, { confirm: true, prune: false });
  fs.rmSync(PRIVATE_BASE, { recursive: true, force: true });
  await assert.rejects(migrate(r2, { confirm: true, prune: true }), /Refusing to prune/);
  assert.ok(s3.objects.has('priv/chat/v.mp4'));
});

// ── temporary files ──────────────────────────────────────────────────────
test('stale temporary files are removed, waiting reel sources are kept', async () => {
  const stale = path.join(STAGING_BASE, 'public', 'videos', 'old.mp4');
  const fresh = path.join(STAGING_BASE, 'public', 'videos', 'new.mp4');
  const source = path.join(STAGING_BASE, 'private', 'reels', 'source', 'queued.mp4');
  for (const file of [stale, fresh, source]) writeFile(file, 'x');
  const old = new Date(Date.now() - 48 * 60 * 60 * 1000);
  for (const file of [stale, source]) fs.utimesSync(file, old, old);

  assert.equal(await sweepStagedFiles(24), 1);
  assert.equal(fs.existsSync(stale), false);
  assert.ok(fs.existsSync(fresh) && fs.existsSync(source));
});
