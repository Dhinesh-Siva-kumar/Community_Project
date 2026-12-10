import { TEST_ROOT } from './setup-env-reels';
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import type { AddressInfo } from 'net';
import type { Server } from 'http';
import bcrypt from 'bcryptjs';

import db from '../src/config/db';
import app from '../src/app';
import { env } from '../src/config/env';
import { generateAccessToken } from '../src/services/token.service';
import { REELS_PRIVATE_MEDIA_DIR, REELS_PUBLIC_DIR, REELS_SOURCE_DIR } from '../src/services/reel-storage.service';
import { isFfmpegAvailable, startReelWorker } from '../src/modules/reels/reels.processing';

/**
 * End-to-end reels tests: a real video goes through the real ffmpeg worker.
 * They need ffmpeg/ffprobe (on PATH, or via FFMPEG_PATH / FFPROBE_PATH) and are
 * skipped with a clear message when it is not installed.
 */

let server: Server;
let base = '';
let ffmpegReady = false;
const created = { users: [] as string[] };
const suffix = Date.now().toString(36);
const videos = {
  short: path.join(TEST_ROOT, 'short.mp4'),
  long: path.join(TEST_ROOT, 'long.mp4'),
  junk: path.join(TEST_ROOT, 'junk.mp4'),
  lowRes: path.join(TEST_ROOT, 'low_res.mp4'),
  landscape: path.join(TEST_ROOT, 'landscape.mp4'),
  square: path.join(TEST_ROOT, 'square.mp4'),
};

interface TestUser { id: string; userName: string; token: string }
type Json = Record<string, any>; // eslint-disable-line @typescript-eslint/no-explicit-any

async function mkUser(label: string, role = 'USER'): Promise<TestUser> {
  const userName = `reel_${label}_${suffix}`;
  const [row] = await db('users')
    .insert({
      user_name: userName,
      display_name: `Reel ${label}`,
      email: `${userName}@example.test`,
      password: await bcrypt.hash('Passw0rd!long', 4),
      role,
      role_level: role === 'ADMIN' ? 100 : 1,
      is_active: true,
    })
    .returning(['id']);
  created.users.push(row.id);
  return { id: row.id, userName, token: generateAccessToken({ sub: row.id, userName, role, roleLevel: role === 'ADMIN' ? 100 : 1 }) };
}

async function api(method: string, url: string, token?: string, body?: unknown, form?: FormData) {
  const headers: Record<string, string> = {};
  if (token) headers['authorization'] = `Bearer ${token}`;
  let payload: string | FormData | undefined;
  if (form) payload = form;
  else if (body !== undefined && method !== 'GET') { headers['content-type'] = 'application/json'; payload = JSON.stringify(body); }
  const res = await fetch(`${base}${url.startsWith('/share') ? '' : '/api'}${url}`, { method, headers, body: payload });
  const text = await res.text();
  let json: Json = {};
  try { json = JSON.parse(text); } catch { /* non-JSON */ }
  return { status: res.status, json, text };
}

/**
 * There is no draft resting state any more: the publish details (caption,
 * hashtags, category, location, visibility, rights confirmation) ride along
 * with the source file in the same request, so a reel auto-publishes the
 * moment ffmpeg finishes with it. `rightsConfirmed` defaults to 'true' here
 * since almost every test is about something else; pass it explicitly to
 * override.
 */
async function uploadReel(user: TestUser, file: string, fields: Record<string, string | string[]> = {}, type = 'video/mp4') {
  const form = new FormData();
  if (!('rightsConfirmed' in fields)) form.append('rightsConfirmed', 'true');
  for (const [k, v] of Object.entries(fields)) {
    if (Array.isArray(v)) for (const item of v) form.append(`${k}[]`, item);
    else form.append(k, v);
  }
  // Public is the default visibility, and a public reel needs a category.
  if (fields['visibility'] !== 'PRIVATE' && !('categoryId' in fields)) form.append('categoryId', await anyCategoryId());
  form.append('video', new Blob([fs.readFileSync(file)], { type }), 'clip.mp4');
  return api('POST', '/reels/uploads', user.token, undefined, form);
}

async function anyCategoryId(): Promise<string> {
  const category = await db('reel_categories').where({ is_active: true }).first();
  return String(category.id);
}

/** Polls until the worker has moved the reel out of PROCESSING. */
async function waitForProcessing(user: TestUser, reelId: string): Promise<Json> {
  for (let i = 0; i < 240; i += 1) {
    const { json } = await api('GET', `/reels/${reelId}`, user.token);
    if (json['status'] && json['status'] !== 'PROCESSING') return json;
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error(`Reel ${reelId} was still PROCESSING after 2 minutes`);
}

/** Upload → processed → auto-published, optionally approved by an admin. */
async function publishedReel(owner: TestUser, admin: TestUser | null, fields: Record<string, string | string[]> = {}): Promise<Json> {
  const up = await uploadReel(owner, videos.short, { caption: 'A test reel', ...fields });
  assert.equal(up.status, 202);
  const pub = await waitForProcessing(owner, up.json['id']);
  if (admin && pub['status'] === 'PENDING') {
    const ok = await api('PUT', `/reels/${pub['id']}/approve`, admin.token);
    assert.equal(ok.status, 200);
    return ok.json;
  }
  return pub;
}

const feedIds = async (tab: string, token?: string): Promise<string[]> =>
  ((await api('GET', `/reels/feed?tab=${tab}&limit=15`, token)).json['data'] as Json[]).map((r) => r['id']);

before(async () => {
  server = app.listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;

  await startReelWorker();
  ffmpegReady = isFfmpegAvailable();
  if (!ffmpegReady) return;

  // Synthetic clips: 6s portrait with audio, and 100s (over the 90s limit).
  const quiet = ['-y', '-loglevel', 'error'];
  execFileSync(env.FFMPEG_PATH, [...quiet, '-f', 'lavfi', '-i', 'testsrc2=size=1080x1920:rate=30:duration=6', '-f', 'lavfi', '-i', 'sine=frequency=440:duration=6',
    '-c:v', 'libx264', '-preset', 'ultrafast', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-shortest', videos.short]);
  // 480x854 clears REEL_MIN_WIDTH/HEIGHT (480) — this clip's only job is to be
  // too long, not too low-res.
  execFileSync(env.FFMPEG_PATH, [...quiet, '-f', 'lavfi', '-i', 'testsrc2=size=480x854:rate=10:duration=100',
    '-c:v', 'libx264', '-preset', 'ultrafast', '-pix_fmt', 'yuv420p', videos.long]);
  // Below REEL_MIN_WIDTH (480) on purpose.
  execFileSync(env.FFMPEG_PATH, [...quiet, '-f', 'lavfi', '-i', 'testsrc2=size=320x568:rate=10:duration=3',
    '-c:v', 'libx264', '-preset', 'ultrafast', '-pix_fmt', 'yuv420p', videos.lowRes]);
  // Landscape and square sources, used to verify the output keeps the source's
  // own aspect ratio instead of being squeezed into a portrait box.
  execFileSync(env.FFMPEG_PATH, [...quiet, '-f', 'lavfi', '-i', 'testsrc2=size=1920x1080:rate=30:duration=4',
    '-c:v', 'libx264', '-preset', 'ultrafast', '-pix_fmt', 'yuv420p', videos.landscape]);
  execFileSync(env.FFMPEG_PATH, [...quiet, '-f', 'lavfi', '-i', 'testsrc2=size=1080x1080:rate=30:duration=4',
    '-c:v', 'libx264', '-preset', 'ultrafast', '-pix_fmt', 'yuv420p', videos.square]);
  fs.writeFileSync(videos.junk, Buffer.alloc(8192, 7));
});

after(async () => {
  if (created.users.length) await db('users').whereIn('id', created.users).del(); // cascades to reels and everything under them
  await db('reel_hashtags').whereNotIn('id', db('reel_hashtag_map').select('hashtag_id')).del();
  await new Promise((r) => server.close(r));
  await db.destroy();
  fs.rmSync(TEST_ROOT, { recursive: true, force: true });
});

const needsFfmpeg = (name: string, fn: () => Promise<void>) =>
  test(name, async (t) => {
    if (!ffmpegReady) { t.skip('ffmpeg/ffprobe not installed — set FFMPEG_PATH and FFPROBE_PATH to run'); return; }
    await fn();
  });

// ── feature flag + access control (no ffmpeg needed) ──────────────────────
test('with REELS_ENABLED off every route except /config answers 404', async () => {
  const user = await mkUser('flag');
  env.REELS_ENABLED = false;
  try {
    assert.equal((await api('GET', '/reels/feed')).status, 404);
    assert.equal((await api('GET', '/reels/me', user.token)).status, 404);
    const config = await api('GET', '/reels/config');
    assert.equal(config.status, 200);
    assert.equal(config.json['enabled'], false);
  } finally {
    env.REELS_ENABLED = true;
  }
  assert.equal((await api('GET', '/reels/feed')).status, 200);
});

test('the CSP lets the video pickers preview a chosen file (media-src allows blob:)', async () => {
  const res = await fetch(`${base}/health`);
  const csp = res.headers.get('content-security-policy') ?? '';
  assert.match(csp, /media-src 'self' blob:/);
});

test('admin routes reject members and guests', async () => {
  const user = await mkUser('nonadmin');
  for (const [method, url] of [['GET', '/reels/admin'], ['GET', '/reels/pending'], ['GET', '/reels/pending-count'], ['GET', '/reels/admin/stats'],
    ['PUT', '/reels/00000000-0000-4000-8000-000000000000/approve'], ['PUT', '/reels/00000000-0000-4000-8000-000000000000/hide'], ['POST', '/reels/categories']] as const) {
    assert.equal((await api(method, url, user.token, {})).status, 403, `${method} ${url} as member`);
    assert.equal((await api(method, url, undefined, {})).status, 401, `${method} ${url} as guest`);
  }
});

test('creating, engaging and "my" endpoints require an account', async () => {
  for (const [method, url] of [['POST', '/reels/uploads'], ['GET', '/reels/me'], ['GET', '/reels/me/saved'],
    ['POST', '/reels/00000000-0000-4000-8000-000000000000/like'], ['POST', '/reels/00000000-0000-4000-8000-000000000000/comments']] as const) {
    assert.equal((await api(method, url, undefined, {})).status, 401, `${method} ${url}`);
  }
});

// ── upload + processing ───────────────────────────────────────────────────
needsFfmpeg('a valid video is transcoded and auto-published as a private reel only its owner can see', async () => {
  const owner = await mkUser('up_owner');
  const other = await mkUser('up_other');

  // PRIVATE needs no admin review, so it goes straight to APPROVED — there is
  // no draft resting state for a new upload any more.
  const up = await uploadReel(owner, videos.short, { trimStartMs: '1000', trimEndMs: '4000', muted: 'true', coverTimeMs: '2000', coverFocusX: '30', coverFocusY: '70', visibility: 'PRIVATE' });
  assert.equal(up.status, 202);
  assert.equal(up.json['status'], 'PROCESSING');
  // Default is center (50/50) until processing finishes and the row is reloaded.
  assert.equal(up.json['coverFocusX'], 30);
  assert.equal(up.json['coverFocusY'], 70);

  const reel = await waitForProcessing(owner, up.json['id']);
  assert.equal(reel['status'], 'APPROVED');
  assert.equal(reel['visibility'], 'PRIVATE');
  assert.ok(Math.abs(reel['durationMs'] - 3000) < 400, `trimmed to ~3s, got ${reel['durationMs']}ms`);
  // The 1080x1920 source already fits inside the portrait edge caps, so it comes out unscaled.
  assert.equal(reel['width'], 1080);
  assert.equal(reel['height'], 1920);
  assert.ok(Math.abs(reel['aspectRatio'] - 1080 / 1920) < 0.001);
  assert.equal(reel['isMuted'], true);
  // The focus point survives processing untouched — it's a display-only crop hint.
  assert.equal(reel['coverFocusX'], 30);
  assert.equal(reel['coverFocusY'], 70);

  // Files are in the private folder; the original source is kept (not deleted)
  // so the reel can be re-processed later without a re-upload.
  const row = await db('reels').where({ id: reel['id'] }).first();
  assert.equal(row.is_public_media, false);
  assert.ok(row.source_file, 'original source is kept after processing');
  assert.ok(fs.existsSync(path.join(REELS_SOURCE_DIR, row.source_file)));
  assert.equal(row.source_width, 1080);
  assert.equal(row.source_height, 1920);
  assert.ok(fs.existsSync(path.join(REELS_PRIVATE_MEDIA_DIR, row.video_file)));
  assert.ok(fs.existsSync(path.join(REELS_PRIVATE_MEDIA_DIR, row.cover_file)));
  assert.equal(fs.existsSync(path.join(REELS_PUBLIC_DIR, row.video_file)), false);

  // The muted output really has no audio stream.
  const streams = execFileSync(env.FFPROBE_PATH, ['-v', 'error', '-show_entries', 'stream=codec_type', '-of', 'csv=p=0', path.join(REELS_PRIVATE_MEDIA_DIR, row.video_file)]).toString();
  assert.equal(streams.includes('audio'), false);

  // Owner gets a signed media URL that streams and honours Range; nobody else gets in.
  assert.match(reel['videoUrl'], /^\/api\/reels\/.+\/media\?token=/);
  const media = await fetch(`${base}${reel['videoUrl']}`, { headers: { range: 'bytes=0-99' } });
  assert.equal(media.status, 206);
  assert.equal(media.headers.get('content-type'), 'video/mp4');
  assert.equal((await fetch(`${base}/api/reels/${reel['id']}/media`)).status, 404, 'no token');
  assert.equal((await fetch(`${base}/api/reels/${reel['id']}/media?token=garbage`)).status, 404, 'bad token');
  const cover = await fetch(`${base}${reel['coverUrl']}`);
  assert.equal(cover.status, 200);
  assert.equal(cover.headers.get('content-type'), 'image/jpeg');

  assert.equal((await api('GET', `/reels/${reel['id']}`, other.token)).status, 404);
  assert.equal((await api('GET', `/reels/${reel['id']}`)).status, 404);
  assert.equal((await feedIds('latest')).includes(reel['id']), false);
});

needsFfmpeg('landscape and square sources keep their own aspect ratio, uncropped and unpadded', async () => {
  const owner = await mkUser('aspect_owner');

  const landscape = await uploadReel(owner, videos.landscape, { visibility: 'PRIVATE' });
  assert.equal(landscape.status, 202);
  const landscapeDone = await waitForProcessing(owner, landscape.json['id']);
  assert.equal(landscapeDone['status'], 'APPROVED');
  // Bounding by long/short edge rather than width/height gives a landscape
  // source the same pixel budget as a portrait one (1920x1080 and 1080x1920
  // are both ~2.07MP), so it comes out unscaled and uncropped.
  assert.equal(landscapeDone['width'], 1920);
  assert.equal(landscapeDone['height'], 1080);
  assert.ok(Math.abs(landscapeDone['aspectRatio'] - 1920 / 1080) < 0.001);
  const landscapeRow = await db('reels').where({ id: landscapeDone['id'] }).first();
  assert.equal(landscapeRow.source_width, 1920);
  assert.equal(landscapeRow.source_height, 1080);

  const square = await uploadReel(owner, videos.square, { visibility: 'PRIVATE' });
  assert.equal(square.status, 202);
  const squareDone = await waitForProcessing(owner, square.json['id']);
  assert.equal(squareDone['status'], 'APPROVED');
  assert.equal(squareDone['width'], 1080);
  assert.equal(squareDone['height'], 1080);
  assert.ok(Math.abs(squareDone['aspectRatio'] - 1) < 0.001);
});

needsFfmpeg('corrupt files and videos longer than 90 seconds are rejected', async () => {
  const owner = await mkUser('bad_owner');

  const junk = await uploadReel(owner, videos.junk);
  assert.equal(junk.status, 202);
  const failedJunk = await waitForProcessing(owner, junk.json['id']);
  assert.equal(failedJunk['status'], 'FAILED');
  assert.equal(failedJunk['processingError'], 'REEL_INVALID_MEDIA');

  const long = await uploadReel(owner, videos.long);
  const failedLong = await waitForProcessing(owner, long.json['id']);
  assert.equal(failedLong['status'], 'FAILED');
  assert.equal(failedLong['processingError'], 'REEL_TOO_LONG');
  assert.equal((await api('POST', `/reels/${failedLong['id']}/publish`, owner.token, { rightsConfirmed: true })).status, 409);

  const lowRes = await uploadReel(owner, videos.lowRes);
  const failedLowRes = await waitForProcessing(owner, lowRes.json['id']);
  assert.equal(failedLowRes['status'], 'FAILED');
  assert.equal(failedLowRes['processingError'], 'REEL_TOO_LOW_RES');

  // A wrong MIME type never reaches the worker.
  const wrongType = await uploadReel(owner, videos.junk, {}, 'application/pdf');
  assert.equal(wrongType.status, 400);
  assert.equal(wrongType.json['code'], 'UPLOAD_INVALID_TYPE');
  assert.equal((await api('POST', '/reels/uploads', owner.token, undefined, new FormData())).status, 400);
});

// ── publish → moderation → feeds ──────────────────────────────────────────
needsFfmpeg('a public reel is invisible until an admin approves it, then appears in every feed', async () => {
  const owner = await mkUser('pub_owner');
  const viewer = await mkUser('pub_viewer');
  const admin = await mkUser('pub_admin', 'ADMIN');

  const category = (await api('GET', '/reels/categories')).json as unknown as Json[];
  assert.ok(category.length >= 1);

  // The rights confirmation now has to ride along with the upload itself —
  // there is no later publish step to check it at.
  assert.equal((await uploadReel(owner, videos.short, { rightsConfirmed: 'false' })).status, 400, 'rights confirmation is required');

  const up = await uploadReel(owner, videos.short, {
    caption: `Pongal kolam ${suffix}`,
    hashtags: ['#Pongal', 'kolam', 'KOLAM'],
    categoryId: String(category[0]!['id']),
    location: 'Chennai',
  });
  assert.equal(up.status, 202);
  const pub = await waitForProcessing(owner, up.json['id']);
  const id = pub['id'] as string;
  assert.deepEqual(pub['hashtags'].map((t: string) => t.toLowerCase()).sort(), ['kolam', 'pongal'], 'hashtags de-duplicated, # stripped');
  assert.equal(pub['status'], 'PENDING');

  assert.equal((await feedIds('latest', viewer.token)).includes(id), false);
  assert.equal((await api('GET', `/reels/${id}`, viewer.token)).status, 404);
  assert.equal((await api('GET', `/share/reel/${id}`)).status, 404);
  const pending = await api('GET', '/reels/pending', admin.token);
  assert.ok((pending.json['data'] as Json[]).some((r) => r['id'] === id));

  const approved = await api('PUT', `/reels/${id}/approve`, admin.token);
  assert.equal(approved.json['status'], 'APPROVED');
  assert.match(approved.json['videoUrl'], /^\/uploads\/reels\/.+\.mp4$/);
  const row = await db('reels').where({ id }).first();
  assert.ok(fs.existsSync(path.join(REELS_PUBLIC_DIR, row.video_file)), 'media moved to the public folder');
  assert.equal(fs.existsSync(path.join(REELS_PRIVATE_MEDIA_DIR, row.video_file)), false);
  assert.equal((await fetch(`${base}${approved.json['videoUrl']}`, { headers: { range: 'bytes=0-9' } })).status, 206);

  for (const tab of ['latest', 'trending', 'forYou']) {
    assert.ok((await feedIds(tab, viewer.token)).includes(id), `in ${tab} for a member`);
    assert.ok((await feedIds(tab)).includes(id), `in ${tab} for a guest`);
  }
  assert.equal((await api('GET', `/reels/${id}`)).status, 200);

  const byTag = await api('GET', '/reels/search?hashtag=kolam');
  assert.ok((byTag.json['data'] as Json[]).some((r) => r['id'] === id));
  const byText = await api('GET', `/reels/search?q=${encodeURIComponent(`kolam ${suffix}`)}`);
  assert.ok((byText.json['data'] as Json[]).some((r) => r['id'] === id));

  const share = await api('GET', `/share/reel/${id}`);
  assert.equal(share.status, 200);
  assert.match(share.text, /og:video/);

  const audit = await db('audit_logs').where({ resource: 'reels', resource_id: id, action: 'REEL_APPROVED', user_id: admin.id }).first();
  assert.ok(audit, 'approval is in the audit log');

  // Editing moderated content sends it back to review and takes the files private again.
  const reedit = await api('PATCH', `/reels/${id}`, owner.token, { caption: 'changed after approval' });
  assert.equal(reedit.json['status'], 'PENDING');
  assert.equal((await feedIds('latest')).includes(id), false);
  assert.equal(fs.existsSync(path.join(REELS_PUBLIC_DIR, row.video_file)), false);
  assert.equal((await api('GET', `/share/reel/${id}`)).status, 404);

  // Reject is non-destructive; hide/unhide work on approved reels only.
  const rejected = await api('PUT', `/reels/${id}/reject`, admin.token, { reason: 'Off topic' });
  assert.equal(rejected.json['status'], 'REJECTED');
  assert.equal((await api('GET', `/reels/${id}`, owner.token)).json['rejectionReason'], 'Off topic');
  assert.equal((await api('PUT', `/reels/${id}/hide`, admin.token, { reason: 'Under review' })).status, 409);
  await api('PUT', `/reels/${id}/approve`, admin.token);
  assert.equal((await api('PUT', `/reels/${id}/hide`, admin.token, { reason: 'Under review' })).json['status'], 'HIDDEN');
  assert.equal((await feedIds('latest')).includes(id), false);
  assert.equal((await api('PUT', `/reels/${id}/unhide`, admin.token)).json['status'], 'APPROVED');
  assert.ok((await feedIds('latest')).includes(id));
});

needsFfmpeg('a private reel never leaves its owner: not in feeds, search, share links or by id', async () => {
  const owner = await mkUser('priv_owner');
  const other = await mkUser('priv_other');

  const reel = await publishedReel(owner, null, { visibility: 'PRIVATE', caption: `secret ${suffix}`, hashtags: ['hidden'] });
  const id = reel['id'] as string;
  assert.equal(reel['status'], 'APPROVED', 'private reels need no review');

  const row = await db('reels').where({ id }).first();
  assert.equal(row.is_public_media, false);
  assert.equal(fs.existsSync(path.join(REELS_PUBLIC_DIR, row.video_file)), false);

  for (const tab of ['latest', 'trending', 'forYou']) assert.equal((await feedIds(tab, other.token)).includes(id), false, tab);
  assert.equal(((await api('GET', `/reels/search?q=${encodeURIComponent(`secret ${suffix}`)}`, other.token)).json['data'] as Json[]).length, 0);
  assert.equal(((await api('GET', '/reels/search?hashtag=hidden', other.token)).json['data'] as Json[]).some((r) => r['id'] === id), false);
  assert.equal((await api('GET', `/reels/${id}`, other.token)).status, 404);
  assert.equal((await api('GET', `/reels/${id}`)).status, 404);
  assert.equal((await api('GET', `/share/reel/${id}`)).status, 404);
  assert.equal((await api('POST', `/reels/${id}/like`, other.token)).status, 404);
  assert.equal((await api('GET', `/reels/${id}/comments`, other.token)).status, 404);
  assert.equal((await fetch(`${base}/uploads/reels/${row.video_file}`)).status, 404, 'not reachable as a static file');

  assert.equal((await api('GET', `/reels/${id}`, owner.token)).status, 200);
  assert.ok(((await api('GET', '/reels/me', owner.token)).json['data'] as Json[]).some((r) => r['id'] === id));

  // Making it public needs review first.
  assert.equal((await api('PATCH', `/reels/${id}`, owner.token, { visibility: 'PUBLIC', categoryId: Number(await anyCategoryId()) })).json['status'], 'PENDING');
});

// ── engagement ────────────────────────────────────────────────────────────
needsFfmpeg('likes, saves, comments and views are counted once and owner-checked', async () => {
  const owner = await mkUser('eng_owner');
  const fan = await mkUser('eng_fan');
  const stranger = await mkUser('eng_stranger');
  const admin = await mkUser('eng_admin', 'ADMIN');
  const id = (await publishedReel(owner, admin))['id'] as string;

  // like
  const liked = await api('POST', `/reels/${id}/like`, fan.token);
  assert.equal(liked.status, 200);
  assert.equal(liked.json['likeCount'], 1);
  assert.equal((await api('POST', `/reels/${id}/like`, fan.token)).status, 409, 'duplicate like');
  const both = await Promise.all([api('POST', `/reels/${id}/like`, stranger.token), api('POST', `/reels/${id}/like`, stranger.token)]);
  assert.deepEqual(both.map((r) => r.status).sort(), [200, 409], 'concurrent duplicate like');
  assert.equal((await db('reels').where({ id }).first()).like_count, 2);
  assert.equal((await api('DELETE', `/reels/${id}/like`, stranger.token)).json['likeCount'], 1);
  assert.equal((await api('DELETE', `/reels/${id}/like`, stranger.token)).status, 404);
  assert.equal((await api('GET', `/reels/${id}`, fan.token)).json['isLiked'], true);

  // save — the list is private to the member
  assert.equal((await api('POST', `/reels/${id}/save`, fan.token)).status, 200);
  assert.equal((await api('POST', `/reels/${id}/save`, fan.token)).status, 409);
  assert.ok(((await api('GET', '/reels/me/saved', fan.token)).json['data'] as Json[]).some((r) => r['id'] === id));
  assert.equal(((await api('GET', '/reels/me/saved', stranger.token)).json['data'] as Json[]).length, 0);
  assert.equal((await api('DELETE', `/reels/${id}/save`, fan.token)).status, 200);

  // comments
  assert.equal((await api('POST', `/reels/${id}/comments`, fan.token, { content: '   ' })).status, 400);
  const c1 = await api('POST', `/reels/${id}/comments`, fan.token, { content: 'Lovely!' });
  assert.equal(c1.status, 201);
  const c2 = await api('POST', `/reels/${id}/comments`, stranger.token, { content: 'Second' });
  const page1 = await api('GET', `/reels/${id}/comments?limit=1`);
  assert.equal(page1.json['data'][0]['content'], 'Second', 'newest first');
  assert.ok(page1.json['nextCursor']);
  const page2 = await api('GET', `/reels/${id}/comments?limit=1&cursor=${page1.json['nextCursor']}`);
  assert.equal(page2.json['data'][0]['content'], 'Lovely!');
  assert.equal(page2.json['nextCursor'], null);
  assert.equal((await api('DELETE', `/reels/comments/${c1.json['id']}`, stranger.token)).status, 404, "cannot delete someone else's comment");
  assert.equal((await api('DELETE', `/reels/comments/${c1.json['id']}`, fan.token)).status, 200, 'own comment');
  assert.equal((await api('DELETE', `/reels/comments/${c2.json['id']}`, owner.token)).status, 200, 'reel owner moderates their comments');
  assert.equal((await db('reels').where({ id }).first()).comment_count, 0);

  // views
  assert.deepEqual((await api('POST', `/reels/${id}/view`, fan.token, { watchMs: 500 })).json, { counted: false }, 'too short');
  assert.deepEqual((await api('POST', `/reels/${id}/view`, fan.token, { watchMs: 4000 })).json, { counted: true });
  assert.deepEqual((await api('POST', `/reels/${id}/view`, fan.token, { watchMs: 6000, completed: true })).json, { counted: false }, 'repeat view');
  assert.deepEqual((await api('POST', `/reels/${id}/view`, owner.token, { watchMs: 6000, completed: true })).json, { counted: false }, 'own reel');
  assert.deepEqual((await api('POST', `/reels/${id}/view`, undefined, { watchMs: 6000, sessionId: 'guest-session-1' })).json, { counted: true }, 'guest with a session id');
  assert.deepEqual((await api('POST', `/reels/${id}/view`, undefined, { watchMs: 6000 })).json, { counted: false }, 'guest without one');
  const counts = await db('reels').where({ id }).first();
  assert.equal(counts.view_count, 2);
  assert.equal(counts.completed_count, 1);

  // report → moderation queue
  const report = await api('POST', '/reports', fan.token, { targetType: 'REEL', targetId: id, reason: 'COPYRIGHT', details: 'Not their video' });
  assert.ok(report.status < 300, `report accepted (${report.status})`);
  const reported = await api('GET', '/reels/admin?reported=true', admin.token);
  const flagged = (reported.json['data'] as Json[]).find((r) => r['id'] === id);
  assert.equal(flagged?.['pendingReports'], 1);

  // ownership
  assert.equal((await api('PATCH', `/reels/${id}`, stranger.token, { caption: 'hijack' })).status, 404);
  assert.equal((await api('DELETE', `/reels/${id}`, stranger.token)).status, 404);
  assert.equal((await api('POST', `/reels/${id}/publish`, stranger.token, { rightsConfirmed: true })).status, 404);

  // delete: soft, gone everywhere, files out of the public folder
  const row = await db('reels').where({ id }).first();
  assert.equal((await api('DELETE', `/reels/${id}`, owner.token)).status, 200);
  assert.equal((await api('GET', `/reels/${id}`, owner.token)).status, 404);
  assert.equal((await feedIds('latest')).includes(id), false);
  assert.ok((await db('reels').where({ id }).first()).deleted_at, 'row kept (soft delete)');
  assert.equal(fs.existsSync(path.join(REELS_PUBLIC_DIR, row.video_file)), false);
});

needsFfmpeg('the upload quota is enforced before the file is accepted', async () => {
  const owner = await mkUser('quota');
  const original = env.REEL_DAILY_UPLOAD_LIMIT;
  env.REEL_DAILY_UPLOAD_LIMIT = 1;
  try {
    const first = await uploadReel(owner, videos.short);
    assert.equal(first.status, 202);
    const second = await uploadReel(owner, videos.short);
    assert.equal(second.status, 429);
    assert.equal(second.json['code'], 'REEL_DAILY_LIMIT');
    await waitForProcessing(owner, first.json['id']);
  } finally {
    env.REEL_DAILY_UPLOAD_LIMIT = original;
  }

  env.REELS_PUBLISHING_ENABLED = false;
  try {
    const blocked = await uploadReel(owner, videos.short);
    assert.equal(blocked.status, 503);
    assert.equal(blocked.json['code'], 'REELS_PUBLISHING_DISABLED');
    assert.equal((await api('GET', '/reels/feed')).status, 200, 'watching still works');
  } finally {
    env.REELS_PUBLISHING_ENABLED = true;
  }
});

// ── background music ──────────────────────────────────────────────────────
async function uploadTrack(admin: TestUser, file: string, fields: Record<string, string>, type = 'audio/mpeg') {
  // Every track needs a source and a licence type.
  fields = { source: 'Test fixture', licenceType: 'ORIGINAL', ...fields };
  const form = new FormData();
  for (const [k, v] of Object.entries(fields)) form.append(k, v);
  form.append('audio', new Blob([fs.readFileSync(file)], { type }), 'song.mp3');
  return api('POST', '/reels/tracks', admin.token, undefined, form);
}

function meanVolume(file: string): number | null {
  const { spawnSync } = require('child_process') as typeof import('child_process');
  const r = spawnSync(env.FFMPEG_PATH, ['-hide_banner', '-nostats', '-i', file, '-af', 'volumedetect', '-vn', '-f', 'null', '-'], { encoding: 'utf8' });
  const m = /mean_volume:\s*(-?[\d.]+) dB/.exec(r.stderr ?? '');
  return m ? Number(m[1]) : null;
}

needsFfmpeg('admins manage the music library; members only pick active tracks', async () => {
  const admin = await mkUser('musicadmin', 'ADMIN');
  const member = await mkUser('musicmember');
  const audio = path.join(TEST_ROOT, 'song.mp3');
  execFileSync(env.FFMPEG_PATH, ['-y', '-loglevel', 'error', '-f', 'lavfi', '-i', 'sine=frequency=880:duration=12', '-c:a', 'libmp3lame', audio]);

  // members cannot add tracks
  assert.equal((await uploadTrack(member, audio, { title: 'Nope', artist: 'Nobody' })).status, 403);
  // a file that is not audio is refused
  const bad = await uploadTrack(admin, videos.junk, { title: 'Junk', artist: 'X' });
  assert.equal(bad.status, 400);

  const made = await uploadTrack(admin, audio, { title: 'Sine Song', artist: 'Test Band', mood: 'Calm' });
  assert.equal(made.status, 201);
  assert.ok(Math.abs(made.json['durationMs'] - 12000) < 400);
  const id = made.json['id'];

  const list = await api('GET', '/reels/tracks', member.token);
  assert.equal(list.status, 200);
  assert.ok((list.json as unknown as Json[]).some((t) => t['id'] === id));
  assert.equal((await api('GET', '/reels/tracks', undefined)).status, 401);

  // hidden tracks disappear for members and cannot be attached
  assert.equal((await api('PATCH', `/reels/tracks/${id}`, admin.token, { isActive: false })).status, 200);
  assert.ok(!((await api('GET', '/reels/tracks', member.token)).json as unknown as Json[]).some((t) => t['id'] === id));
  const blocked = await uploadReel(member, videos.short, { trackId: id });
  assert.equal(blocked.status, 400);
  assert.equal(blocked.json['code'], 'REEL_TRACK_NOT_FOUND');
  assert.equal((await api('PATCH', `/reels/tracks/${id}`, admin.token, { isActive: true })).status, 200);

  // the track is mixed into the processed video
  const withMusic = await uploadReel(member, videos.short, { trackId: id, trackStartMs: '2000', originalVolume: '0', musicVolume: '100', muted: 'false' });
  assert.equal(withMusic.status, 202);
  const done = await waitForProcessing(member, withMusic.json['id']);
  // PUBLIC (the default) waits for review — there is no draft resting state.
  assert.equal(done['status'], 'PENDING');
  assert.equal(done['music']['title'], 'Sine Song');
  assert.equal(done['isMuted'], false);
  const row = await db('reels').where({ id: done['id'] }).first();
  const mixed = path.join(REELS_PRIVATE_MEDIA_DIR, row.video_file);
  const level = meanVolume(mixed);
  assert.ok(level !== null && level > -50, `the music is audible in the reel (mean ${String(level)} dB)`);

  // original sound muted and no music => silent
  const silent = await uploadReel(member, videos.short, { muted: 'true' });
  const silentDone = await waitForProcessing(member, silent.json['id']);
  assert.equal(silentDone['music'], null);
  assert.equal(silentDone['isMuted'], true);

  // removing the track keeps the published reel's credit but hides it from the list
  assert.equal((await api('DELETE', `/reels/tracks/${id}`, admin.token)).status, 200);
  assert.ok(!((await api('GET', '/reels/tracks?all=1', admin.token)).json as unknown as Json[]).some((t) => t['id'] === id));
  const after = await api('GET', `/reels/${done['id']}`, member.token);
  assert.equal(after.json['music']['title'], 'Sine Song');
});
