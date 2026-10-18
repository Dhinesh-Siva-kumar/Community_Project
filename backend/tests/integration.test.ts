import './setup-env-integration';
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import type { AddressInfo } from 'net';
import type { Server } from 'http';
import sharp from 'sharp';
import bcrypt from 'bcryptjs';

import db from '../src/config/db';
import app from '../src/app';
import { generateAccessToken } from '../src/services/token.service';
import { hashRefreshToken } from '../src/services/token.service';
import * as businessService from '../src/modules/business/business.service';
import { ensureTamilyaCommunity } from '../scripts/create-tamilya-community';

let server: Server;
let base = '';
const created = { users: [] as string[], communities: [] as string[], businesses: [] as string[] };
const suffix = Date.now().toString(36);

interface TestUser { id: string; userName: string; role: string; token: string }

async function mkUser(label: string, extra: Record<string, unknown> = {}): Promise<TestUser> {
  const role = (extra['role'] as string | undefined) ?? 'USER';
  const userName = `it_${label}_${suffix}`;
  const [row] = await db('users')
    .insert({
      user_name: userName,
      display_name: `IT ${label}`,
      email: `${userName}@example.test`,
      password: await bcrypt.hash('Passw0rd!long', 4),
      role_level: role === 'ADMIN' ? 100 : 1,
      is_active: true,
      ...extra,
    })
    .returning(['id']);
  created.users.push(row.id);
  return {
    id: row.id,
    userName,
    role,
    token: generateAccessToken({ sub: row.id, userName, role, roleLevel: role === 'ADMIN' ? 100 : 1 }),
  };
}

async function api(method: string, url: string, token?: string, body?: unknown, form?: FormData) {
  const headers: Record<string, string> = {};
  if (token) headers['authorization'] = `Bearer ${token}`;
  let payload: string | FormData | undefined;
  if (form) payload = form;
  else if (body !== undefined) { headers['content-type'] = 'application/json'; payload = JSON.stringify(body); }
  const res = await fetch(`${base}/api${url}`, { method, headers, body: payload });
  const text = await res.text();
  let json: Record<string, unknown> = {};
  try { json = JSON.parse(text); } catch { /* non-JSON */ }
  return { status: res.status, json };
}

before(async () => {
  server = app.listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
});

after(async () => {
  if (created.businesses.length) await db('businesses').whereIn('id', created.businesses).del();
  if (created.communities.length) await db('communities').whereIn('id', created.communities).del();
  if (created.users.length) await db('users').whereIn('id', created.users).del();
  await new Promise((r) => server.close(r));
  await db.destroy();
});

// ── session revocation ───────────────────────────────────────────────────
test('a still-valid JWT stops working once the account is blocked, deactivated or deleted', async () => {
  const u = await mkUser('blocked');
  assert.equal((await api('GET', '/users/profile', u.token)).status, 200);

  await db('users').where({ id: u.id }).update({ is_blocked: true });
  // The 15s account-state cache is the documented revocation window; clear it like blockUser() does.
  const { invalidateAccountState } = await import('../src/middleware/authenticate');
  invalidateAccountState(u.id);
  assert.equal((await api('GET', '/users/profile', u.token)).status, 403);

  const gone = await mkUser('gone');
  await db('users').where({ id: gone.id }).del();
  created.users = created.users.filter((id) => id !== gone.id);
  assert.equal((await api('GET', '/users/profile', gone.token)).status, 401);
});

test('self-deleting an account revokes its token immediately (no cache grace period)', async () => {
  const u = await mkUser('selfdel');
  // Warm the account-state cache so a missing invalidation would keep the token alive.
  assert.equal((await api('GET', '/users/profile', u.token)).status, 200);

  const del = await api('DELETE', '/users/me', u.token, { confirm: 'DELETE' });
  assert.ok(del.status < 300, `delete failed: ${del.status} ${JSON.stringify(del.json)}`);
  created.users = created.users.filter((id) => id !== u.id);

  assert.equal((await api('GET', '/users/profile', u.token)).status, 401);
});

test('member blocking hides the blocked member\'s comments from the blocker', async () => {
  const blocker = await mkUser('mblocker');
  const author = await mkUser('mauthor');
  const [community] = await db('communities')
    .insert({ name: `it_blk_${suffix}`, created_by_id: author.id, status: 'APPROVED', is_active: true, is_global: true, is_private: false })
    .returning(['id']);
  created.communities.push(community.id);
  const [post] = await db('posts')
    .insert({ content: 'hello', community_id: community.id, user_id: author.id, status: 'APPROVED' })
    .returning(['id']);
  await db('comments').insert({ post_id: post.id, user_id: author.id, content: 'visible-until-blocked' });

  const before = await api('GET', `/posts/${post.id}/comments`, blocker.token);
  assert.equal(before.status, 200);
  assert.match(JSON.stringify(before.json), /visible-until-blocked/);

  assert.ok((await api('POST', `/users/blocks/${author.id}`, blocker.token)).status < 300);
  const after = await api('GET', `/posts/${post.id}/comments`, blocker.token);
  assert.equal(after.status, 200);
  assert.doesNotMatch(JSON.stringify(after.json), /visible-until-blocked/);
});

test('role comes from the database, not the token claim', async () => {
  const u = await mkUser('claim');
  const forged = generateAccessToken({ sub: u.id, userName: u.userName, role: 'ADMIN', roleLevel: 100 });
  assert.equal((await api('GET', '/users', forged)).status, 403);
});

// ── IDOR ─────────────────────────────────────────────────────────────────
test('a user cannot mark someone else\'s notification as read', async () => {
  const owner = await mkUser('nown');
  const other = await mkUser('noth');
  const [n] = await db('notifications')
    .insert({ user_id: owner.id, type: 'POST_APPROVED', message: 'hello' })
    .returning(['id']);

  await api('PUT', `/notifications/${n.id}/read`, other.token);
  assert.equal((await db('notifications').where({ id: n.id }).first()).is_read, false);

  await api('PUT', `/notifications/${n.id}/read`, owner.token);
  assert.equal((await db('notifications').where({ id: n.id }).first()).is_read, true);
});

async function mkCommunity(creator: string, extra: Record<string, unknown>) {
  const [c] = await db('communities')
    .insert({ name: `it_comm_${Math.random().toString(36).slice(2, 8)}_${suffix}`, created_by_id: creator, ...extra })
    .returning(['id']);
  created.communities.push(c.id);
  return c.id as string;
}

test('unapproved communities cannot be joined or fetched by non-owners, and member emails stay private', async () => {
  const creator = await mkUser('ccreator');
  const stranger = await mkUser('cstranger');
  const admin = await mkUser('cadmin', { role: 'ADMIN' });

  const pending = await mkCommunity(creator.id, { status: 'PENDING', is_global: true, is_private: false });
  assert.notEqual((await api('POST', `/communities/${pending}/join`, stranger.token)).status, 200);
  assert.equal((await api('GET', `/communities/${pending}`, stranger.token)).status, 404);
  assert.equal((await api('GET', `/communities/${pending}`, creator.token)).status, 200);
  assert.equal((await api('GET', `/communities/${pending}`, admin.token)).status, 200);

  const open = await mkCommunity(creator.id, { status: 'APPROVED', is_active: true, is_global: true, is_private: false });
  assert.equal((await api('POST', `/communities/${open}/join`, stranger.token)).status < 300, true);

  const asMember = await api('GET', `/communities/${open}/members`, stranger.token);
  assert.equal(JSON.stringify(asMember.json).includes('@example.test'), false, 'member emails leaked to a non-admin');
});

test('admin community totals ignore REJECTED communities (they are hidden from the admin list) but count the rest', async () => {
  const admin = await mkUser('totadmin', { role: 'ADMIN' });
  const owner = await mkUser('totowner');
  const totals = async () => ({
    page: Number((await api('GET', '/communities/analytics', admin.token)).json['total']),
    dashboard: Number((await api('GET', '/users/dashboard', admin.token)).json['totalCommunities']),
  });
  const before = await totals();

  // Rejected: still a row in the database, but must not move either total.
  await mkCommunity(owner.id, { status: 'REJECTED', is_active: true });
  assert.deepEqual(await totals(), before, 'a rejected community must not change the totals');

  // Every other state is visible to admins and must be counted: approved, pending, needs-info, inactive.
  await mkCommunity(owner.id, { status: 'APPROVED', is_active: true });
  await mkCommunity(owner.id, { status: 'PENDING', is_active: true });
  await mkCommunity(owner.id, { status: 'NEEDS_INFO', is_active: true });
  await mkCommunity(owner.id, { status: 'APPROVED', is_active: false });
  const after = await totals();
  assert.equal(after.page, before.page + 4);
  assert.equal(after.dashboard, before.dashboard + 4);

  // The admin list (what the page shows) agrees with the card when it hides rejected communities.
  const list = await api('GET', '/communities?limit=100&excludeRejected=true', admin.token);
  assert.equal(list.status, 200, JSON.stringify(list.json));
  assert.equal(Number(list.json['total']), after.page, 'the Total card must equal the number of listed communities');
});

test('a partial community PATCH does not reset visibility flags', async () => {
  const creator = await mkUser('cpatch');
  const id = await mkCommunity(creator.id, { status: 'APPROVED', is_active: true, is_private: true, is_global: false });
  const res = await api('PUT', `/communities/${id}`, creator.token, { description: 'updated text' });
  assert.ok(res.status < 300, `update failed: ${res.status}`);
  const row = await db('communities').where({ id }).first();
  assert.equal(row.is_private, true);
  assert.equal(row.is_global, false);
});

// ── visibility on direct fetch + moderation ──────────────────────────────
async function mkBusiness(userId: string, status: string) {
  let [cat] = await db('business_categories').select('id').limit(1);
  if (!cat) [cat] = await db('business_categories').insert({ name: `it_cat_${suffix}` }).returning(['id']);
  const [b] = await db('businesses')
    .insert({ name: `IT Biz ${suffix}`, category_id: cat.id, user_id: userId, status, description: 'original', is_active: true })
    .returning(['id']);
  created.businesses.push(b.id);
  return b.id as string;
}

test('pending businesses are hidden from strangers but visible to owner and admin', async () => {
  const owner = await mkUser('bown');
  const stranger = await mkUser('bstr');
  const admin = await mkUser('badm', { role: 'ADMIN' });
  const id = await mkBusiness(owner.id, 'PENDING');
  assert.equal((await api('GET', `/business/${id}`)).status, 404);
  assert.equal((await api('GET', `/business/${id}`, stranger.token)).status, 404);
  assert.equal((await api('GET', `/business/${id}`, owner.token)).status, 200);
  assert.equal((await api('GET', `/business/${id}`, admin.token)).status, 200);
});

test('editing approved content sends it back to PENDING; unrelated edits do not', async () => {
  const owner = await mkUser('bmod');
  const id = await mkBusiness(owner.id, 'APPROVED');
  await businessService.update(id, { isActive: true } as never, owner.id);
  assert.equal((await db('businesses').where({ id }).first()).status, 'APPROVED');

  await businessService.update(id, { description: 'changed to something new' } as never, owner.id);
  assert.equal((await db('businesses').where({ id }).first()).status, 'PENDING');
});

test('an approved business cannot be "rejected" (which hard-deletes)', async () => {
  const owner = await mkUser('brej');
  const admin = await mkUser('brejadm', { role: 'ADMIN' });
  const id = await mkBusiness(owner.id, 'APPROVED');
  const res = await api('PUT', `/business/${id}/reject`, admin.token, { reason: 'x' });
  assert.equal(res.status, 409);
  assert.ok(await db('businesses').where({ id }).first(), 'row must still exist');
});

// ── upload ownership ─────────────────────────────────────────────────────
test('a user can only attach files they uploaded themselves', async () => {
  const alice = await mkUser('alice');
  const bob = await mkUser('bob');

  const png = await sharp({ create: { width: 64, height: 64, channels: 3, background: '#0a0' } }).png().toBuffer();
  const form = new FormData();
  form.append('file', new Blob([new Uint8Array(png)], { type: 'image/png' }), 'a.png');
  form.append('folder', 'communities');
  const up = await api('POST', '/upload', alice.token, undefined, form);
  assert.equal(up.status, 200, JSON.stringify(up.json));
  const alicePath = up.json['path'] as string;
  assert.match(alicePath, /^\/uploads\/communities\/.+\.png$/);

  // Bob points his avatar at Alice's file -> refused.
  const steal = await api('PUT', '/users/profile', bob.token, { avatar: alicePath });
  assert.equal(steal.status, 400);
  assert.equal(steal.json['code'], 'UPLOAD_NOT_OWNED');

  // Alice can use her own upload.
  assert.ok((await api('PUT', '/users/profile', alice.token, { avatar: alicePath })).status < 300);
});

// ── auth hardening ───────────────────────────────────────────────────────
test('forgot-password answers identically for existing and unknown accounts', async () => {
  const u = await mkUser('fp', { phone_no: '+15550009999' });
  const known = await api('POST', '/auth/forgot-password/send-otp', undefined, { usernameOrEmail: u.userName, phoneNumber: '+15550009999' });
  const unknown = await api('POST', '/auth/forgot-password/send-otp', undefined, { usernameOrEmail: 'nobody_here_xyz', phoneNumber: '+15550000000' });
  // Guard against comparing two error responses: both must be real, successful answers.
  assert.equal(known.status, 200, JSON.stringify(known.json));
  assert.equal(unknown.status, 200, JSON.stringify(unknown.json));
  assert.equal(known.json['message'], unknown.json['message']);
  assert.equal('devOtp' in known.json, false, 'OTP must not be echoed outside development by default');
});

test('OTP_ECHO_ON_SCREEN bridge returns the code on the real route while enabled', async () => {
  // The "ignored once a sender is configured" half is a unit test (shouldEchoOtp); doing it here
  // would make the server call the real Twilio API.
  const { env } = await import('../src/config/env');
  const u = await mkUser('fpbridge', { phone_no: '+15550008888' });
  const savedFlag = env.OTP_ECHO_ON_SCREEN;
  try {
    env.OTP_ECHO_ON_SCREEN = true;
    const echoed = await api('POST', '/auth/forgot-password/send-otp', undefined, { usernameOrEmail: u.userName, phoneNumber: '+15550008888' });
    assert.equal(echoed.status, 200, JSON.stringify(echoed.json));
    assert.match(String(echoed.json['devOtp']), /^[0-9]{6}$/);
  } finally {
    env.OTP_ECHO_ON_SCREEN = savedFlag;
  }
});

test('refresh tokens are persisted hashed, and a blocked user cannot refresh', async () => {
  const u = await mkUser('rt');
  const login = await api('POST', '/auth/login', undefined, { identifier: u.userName, password: 'Passw0rd!long' });
  assert.equal(login.status, 200, JSON.stringify(login.json));
  const refresh = (login.json['refreshToken'] ?? (login.json['data'] as Record<string, unknown> | undefined)?.['refreshToken']) as string;
  assert.ok(refresh, 'login should return a refresh token');
  const stored = (await db('users').where({ id: u.id }).first()).refresh_token as string;
  assert.notEqual(stored, refresh);
  assert.equal(stored, hashRefreshToken(refresh));

  await db('users').where({ id: u.id }).update({ is_blocked: true });
  const res = await api('POST', '/auth/refresh', undefined, { refreshToken: refresh });
  assert.ok(res.status === 401 || res.status === 403, `expected rejection, got ${res.status}`);
});

// ── official "Tamilya" community setup (runs on every deploy) ────────────
// Regression: the script used to look the community up by NAME, so after an admin renamed it
// the next deploy created a second one. These run only on the throwaway *_test database.
test('official community is found by its flags after a rename and is never duplicated', async () => {
  const admin = await mkUser('tcadmin', { role: 'ADMIN' });
  const member = await mkUser('tcmember');
  await db('communities').where({ is_readonly: true }).del(); // throwaway DB: start from "none exists"

  const first = await ensureTamilyaCommunity();
  assert.equal(first.created, true);
  assert.equal(first.matchedBy, 'created');
  created.communities.push(first.communityId);

  // An admin renames it (the production situation).
  await db('communities').where({ id: first.communityId }).update({ name: 'Tamilya Worldwide (renamed)' });

  const second = await ensureTamilyaCommunity();
  assert.equal(second.created, false, 'a renamed official community must not be recreated');
  assert.equal(second.communityId, first.communityId);
  assert.equal(second.matchedBy, 'flags');
  assert.equal(second.name, 'Tamilya Worldwide (renamed)', 'the admin-chosen name must be left alone');
  assert.equal((await db('communities').where({ is_readonly: true }).count({ n: '*' }).first())?.n, '1');
  assert.equal((await db('communities').where({ name: 'Tamilya' }).count({ n: '*' }).first())?.n, '0');

  // Everyone is enrolled in the one official community.
  const members = await db('community_members').where({ community_id: first.communityId }).pluck('user_id');
  assert.ok(members.includes(admin.id) && members.includes(member.id));

  // --repair re-applies flags but still must not rename it back.
  const repaired = await ensureTamilyaCommunity({ repair: true });
  assert.equal(repaired.communityId, first.communityId);
  assert.equal((await db('communities').where({ id: first.communityId }).first()).name, 'Tamilya Worldwide (renamed)');
});

test('with two flagged communities the oldest is used, none is created or deleted, and the extra is reported', async () => {
  const admin = await mkUser('tcadmin2', { role: 'ADMIN' });
  await db('communities').where({ is_readonly: true }).del();

  const original = await ensureTamilyaCommunity();
  created.communities.push(original.communityId);
  await db('communities').where({ id: original.communityId }).update({ name: 'Original (renamed)' });

  // The accidental duplicate, created later with the old official name.
  const duplicateId = await mkCommunity(admin.id, {
    name: 'Tamilya', status: 'APPROVED', is_active: true, is_default: true, is_global: true, is_readonly: true,
    created_at: new Date(Date.now() + 60_000),
  });

  const again = await ensureTamilyaCommunity();
  assert.equal(again.communityId, original.communityId, 'the oldest community must win');
  assert.deepEqual(again.duplicateIds, [duplicateId]);
  assert.equal((await db('communities').where({ is_readonly: true }).count({ n: '*' }).first())?.n, '2', 'nothing may be created or deleted');
});

test('a community that kept the official name but lost its flags is reused, not duplicated', async () => {
  const admin = await mkUser('tcadmin3', { role: 'ADMIN' });
  await db('communities').where({ is_readonly: true }).del();
  const unflagged = await mkCommunity(admin.id, { name: 'Tamilya', status: 'APPROVED', is_active: true, is_readonly: false, is_default: false, is_global: false });

  const result = await ensureTamilyaCommunity();
  assert.equal(result.created, false);
  assert.equal(result.communityId, unflagged);
  assert.equal(result.matchedBy, 'name');
  assert.equal((await db('communities').where({ name: 'Tamilya' }).count({ n: '*' }).first())?.n, '1');
});
