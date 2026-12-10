import './setup-env';
import test from 'node:test';
import assert from 'node:assert/strict';
import jwt from 'jsonwebtoken';
import sharp from 'sharp';
import type { Request, Response } from 'express';

import { hashRefreshToken, refreshTokenMatches, verifyAccessToken, generateAccessToken } from '../src/services/token.service';
import { httpUrl } from '../src/common/dto/url';
import * as otp from '../src/services/otp.service';
import { authenticate } from '../src/middleware/authenticate';
import { imageServeWithCache, setUploadCacheHeaders } from '../src/middleware/cacheHeaders';
import { RegisterDto } from '../src/modules/auth/auth.dto';
import { ChangePasswordDto } from '../src/modules/users/users.dto';
import { HEARD_ABOUT_OPTIONS, heardAboutLabel } from '../src/common/dto/heard-about';
import { errorHandler, AppError } from '../src/middleware/errorHandler';
import { saveBufferToFile } from '../src/services/upload-storage.service';
import { escapeLike } from '../src/common/like';
import { contentChanged } from '../src/common/moderation';
import { assertOwnsUploads } from '../src/services/upload-ownership.service';
import { env } from '../src/config/env';
import { shouldEchoOtp } from '../src/services/otp.service';

// ── tokens ──────────────────────────────────────────────────────────────
test('refresh token is compared by hash, constant-time, and legacy plaintext still works', () => {
  const raw = 'header.payload.signature';
  assert.ok(refreshTokenMatches(hashRefreshToken(raw), raw));
  assert.ok(refreshTokenMatches(raw, raw)); // legacy row
  assert.equal(refreshTokenMatches(hashRefreshToken(raw), 'other'), false);
  assert.equal(refreshTokenMatches(null, raw), false);
});

test('JWT verification rejects alg=none and tokens signed with another secret', () => {
  const payload = { sub: 'u1', userName: 'x', role: 'USER', roleLevel: 1 };
  const unsigned = jwt.sign(payload, '', { algorithm: 'none' });
  assert.throws(() => verifyAccessToken(unsigned));
  assert.throws(() => verifyAccessToken(jwt.sign(payload, 'z'.repeat(40))));
  assert.equal(verifyAccessToken(generateAccessToken(payload)).sub, 'u1');
});

// ── authenticate fails closed before touching the DB ─────────────────────
test('authenticate rejects missing and forged tokens with 401', async () => {
  const run = async (header?: string) => {
    let err: unknown;
    await authenticate({ headers: header ? { authorization: header } : {} } as Request, {} as Response, (e?: unknown) => { err = e; });
    return err as AppError;
  };
  assert.equal((await run()).statusCode, 401);
  assert.equal((await run('Bearer not.a.jwt')).statusCode, 401);
  assert.equal((await run(`Bearer ${jwt.sign({ sub: 'u' }, '', { algorithm: 'none' })}`)).statusCode, 401);
});

// ── URL validation ───────────────────────────────────────────────────────
test('httpUrl accepts http(s) and rejects script/data schemes', () => {
  const schema = httpUrl();
  assert.ok(schema.safeParse('https://example.com/a?b=1').success);
  for (const bad of ['javascript:alert(1)', 'data:text/html,<script>', 'ftp://x.y', 'not a url', '//evil.com']) {
    assert.equal(schema.safeParse(bad).success, false, bad);
  }
});

// ── OTP brute-force lockout ──────────────────────────────────────────────
test('OTP: failed guesses survive regeneration and lock the number out', () => {
  const phone = '+15550000001';
  otp.generateOtp(phone);
  assert.equal(otp.verifyOtp(phone, '000000').message, 'Invalid OTP');
  assert.equal(otp.verifyOtp(phone, '000001').message, 'Invalid OTP');
  assert.equal(otp.verifyOtp(phone, '000002').message, 'Too many failed attempts'); // limit = 3
  // Requesting a fresh OTP must NOT reset the counter.
  assert.throws(() => otp.generateOtp(phone), (e: unknown) => (e as AppError).statusCode === 429);
});

test('OTP: correct code verifies', () => {
  const phone = '+15550000002';
  const code = otp.generateOtp(phone);
  assert.equal(otp.verifyOtp(phone, code === '999999' ? '999998' : '999999').success, false);
  assert.equal(otp.verifyOtp(phone, code).success, true);
});

// ── /uploads response headers ────────────────────────────────────────────
function serve(pathname: string) {
  const headers: Record<string, string> = {};
  const res = { set: (k: string, v: string) => { headers[k.toLowerCase()] = v; } } as unknown as Response;
  imageServeWithCache({ path: pathname, url: pathname } as Request, res, () => undefined);
  return headers;
}

test('/uploads: html is forced to download, images render inline, everything is nosniff+sandboxed', () => {
  const html = serve('/posts/x.html');
  assert.equal(html['content-disposition'], 'attachment');
  assert.equal(html['x-content-type-options'], 'nosniff');
  assert.match(html['content-security-policy'] ?? '', /sandbox/);
  assert.equal(serve('/posts/x.svg')['content-disposition'], 'attachment');
  assert.equal(serve('/posts/x.png')['content-disposition'], undefined);
});

test('/uploads: cache headers are added only for files that exist, never up front', () => {
  assert.equal(serve('/posts/missing.png')['cache-control'], undefined);
  const headers: Record<string, string> = {};
  setUploadCacheHeaders({ setHeader: (k: string, v: string) => { headers[k.toLowerCase()] = v; } } as unknown as Response, '/x/posts/a.png');
  assert.equal(headers['cache-control'], 'public, max-age=2592000, immutable');
});

test('/uploads: reels get a short cache lifetime, matching the R2 metadata', () => {
  const headers: Record<string, string> = {};
  setUploadCacheHeaders({ setHeader: (k: string, v: string) => { headers[k.toLowerCase()] = v; } } as unknown as Response, '/x/uploads/reels/a.mp4');
  assert.equal(headers['cache-control'], 'public, max-age=3600');
});

// ── upload extension comes from content, never the client filename ───────
test('saveBufferToFile ignores a hostile client filename', async () => {
  const png = await sharp({ create: { width: 4, height: 4, channels: 3, background: '#fff' } }).png().toBuffer();
  const stored = await saveBufferToFile(png, 'evil.html', 'posts');
  assert.match(stored, /\.png$/);
  await assert.rejects(() => saveBufferToFile(Buffer.from('<script>alert(1)</script>'), 'x.png', 'posts'));
});

// ── error handler ────────────────────────────────────────────────────────
function runErrorHandler(err: unknown) {
  const out: { status?: number; body?: Record<string, unknown> } = {};
  const res = {
    setHeader: () => undefined,
    status(s: number) { out.status = s; return this; },
    json(b: Record<string, unknown>) { out.body = b; return this; },
  } as unknown as Response;
  const origError = console.error;
  console.error = () => undefined;
  errorHandler(err, {} as Request, res, () => undefined);
  console.error = origError;
  return out;
}

test('errorHandler maps body-parser errors to 4xx and never leaks internals on 500', () => {
  const tooLarge = runErrorHandler(Object.assign(new Error('request entity too large'), { status: 413, type: 'entity.too.large' }));
  assert.equal(tooLarge.status, 413);
  const bad = runErrorHandler(Object.assign(new SyntaxError('Unexpected token'), { status: 400, type: 'entity.parse.failed' }));
  assert.equal(bad.status, 400);
  assert.equal(JSON.stringify(bad.body).includes('Unexpected token'), false);

  const boom = runErrorHandler(new Error('select * from users where password = ...'));
  assert.equal(boom.status, 500);
  assert.equal(boom.body?.['message'], 'Internal server error');
  assert.equal('stack' in (boom.body ?? {}), false);
});

// ── LIKE escaping ────────────────────────────────────────────────────────
test('escapeLike makes %, _ and backslash literal', () => {
  assert.equal(escapeLike('50%_off'), '50\\%\\_off');
  assert.equal(escapeLike('a\\b'), 'a\\\\b');
  assert.equal(escapeLike('plain text'), 'plain text');
});

// ── moderation change detection ──────────────────────────────────────────
test('contentChanged ignores resent-but-unchanged values and detects real edits', () => {
  const row = { name: 'Cafe', images: ['/uploads/a.png'], phone: null };
  const fields = { name: 'name', images: 'images', phone: 'phone' };
  assert.equal(contentChanged({ name: 'Cafe', images: ['/uploads/a.png'] }, row, fields), false);
  assert.equal(contentChanged({}, row, fields), false);
  assert.equal(contentChanged({ name: 'Cafe 2' }, row, fields), true);
  assert.equal(contentChanged({ images: ['/uploads/b.png'] }, row, fields), true);
  assert.equal(contentChanged({ phone: '123' }, row, fields), true);
});

// ── upload reference checks that need no DB ─────────────────────────────
test('assertOwnsUploads short-circuits for admins, empty input, external URLs and already-attached files', async () => {
  await assertOwnsUploads('u1', true, ['/uploads/x/a.png']);
  await assertOwnsUploads('u1', false, undefined);
  await assertOwnsUploads('u1', false, ['https://cdn.example.com/a.png']);
  await assertOwnsUploads('u1', false, ['/uploads/x/a.png'], ['/uploads/x/a.png']);
});

// ── OTP on-screen bridge ─────────────────────────────────────────────────
test('shouldEchoOtp: off by default, on in development, opt-in bridge only while no sender is configured', () => {
  const saved = { ...env };
  const set = (patch: Partial<typeof env>) => Object.assign(env, saved, patch);
  try {
    const noSender = { TWILIO_ACCOUNT_SID: undefined, TWILIO_AUTH_TOKEN: undefined, TWILIO_WHATSAPP_FROM: undefined, TWILIO_SMS_FROM: undefined };

    set({ ...noSender, NODE_ENV: 'production', OTP_ECHO_ON_SCREEN: false });
    assert.equal(shouldEchoOtp(), false, 'production without the flag must not echo');

    set({ ...noSender, NODE_ENV: 'development', OTP_ECHO_ON_SCREEN: false });
    assert.equal(shouldEchoOtp(), true, 'development echoes');

    set({ ...noSender, NODE_ENV: 'production', OTP_ECHO_ON_SCREEN: true });
    assert.equal(shouldEchoOtp(), true, 'bridge flag echoes while no sender exists');

    set({ NODE_ENV: 'production', OTP_ECHO_ON_SCREEN: true, TWILIO_ACCOUNT_SID: 'AC1', TWILIO_AUTH_TOKEN: 't', TWILIO_SMS_FROM: '+15550001111' });
    assert.equal(shouldEchoOtp(), false, 'configuring a sender switches the bridge off even if the flag remains');
  } finally {
    Object.assign(env, saved);
  }
});

// ── registration source ──────────────────────────────────────────────────
const baseRegister = { user_name: 'new_user1', display_name: 'New User', phone_no: '+15550001111', password: 'Str0ng!Passw0rd#', country_id: 1 };

test('RegisterDto: heard_about accepts every listed option, rejects others, and may be omitted', () => {
  for (const code of HEARD_ABOUT_OPTIONS) {
    assert.equal(RegisterDto.safeParse({ ...baseRegister, heard_about: code }).success, true, code);
  }
  assert.equal(RegisterDto.safeParse({ ...baseRegister, heard_about: 'tiktok' }).success, false);
  assert.equal(RegisterDto.safeParse(baseRegister).success, true); // mobile app / Google don't send it
});

test('heardAboutLabel gives the English label for the CSV export', () => {
  assert.equal(heardAboutLabel('friend_family'), 'Friend / Family');
  assert.equal(heardAboutLabel(null), '');
});

// ── self-service password change ────────────────────────────────────────
test('ChangePasswordDto needs the current password, a strong new one, and a different one', () => {
  const ok = { currentPassword: 'Old#Pass1', newPassword: 'New#Pass22' };
  assert.equal(ChangePasswordDto.safeParse(ok).success, true);
  assert.equal(ChangePasswordDto.safeParse({ ...ok, currentPassword: '' }).success, false);
  assert.equal(ChangePasswordDto.safeParse({ ...ok, newPassword: 'weak' }).success, false);
  const same = ChangePasswordDto.safeParse({ currentPassword: 'Same#Pass1', newPassword: 'Same#Pass1' });
  assert.equal(same.success, false);
  assert.equal(ChangePasswordDto.safeParse({ newPassword: 'New#Pass22' }).success, false);
});
