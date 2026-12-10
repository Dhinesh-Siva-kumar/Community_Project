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

// ── one-to-one chat ──────────────────────────────────────────────────────
async function mkConnectedPair(label: string) {
  const { env } = await import('../src/config/env');
  (env as { STUDENT_CONNECT_MODEL: string }).STUDENT_CONNECT_MODEL = 'IN_APP_CHAT';
  const a = await mkUser(`${label}a`);
  const b = await mkUser(`${label}b`);
  const [x, y] = [a.id, b.id].sort();
  await db('student_connections').insert({ user_a_id: x, user_b_id: y });
  return { a, b };
}

test('chat: only connected users can start a conversation, get-or-create is idempotent', async () => {
  const { a, b } = await mkConnectedPair('chs');
  const stranger = await mkUser('chstranger');

  const denied = await api('POST', '/chat/conversations', stranger.token, { otherUserId: a.id, contextType: 'student_connect' });
  assert.equal(denied.status, 403);

  const first = await api('POST', '/chat/conversations', a.token, { otherUserId: b.id, contextType: 'student_connect' });
  const second = await api('POST', '/chat/conversations', b.token, { otherUserId: a.id, contextType: 'student_connect' });
  assert.equal(first.status, 200);
  assert.equal(first.json['id'], second.json['id']);
});

test('chat: outsiders cannot read, send to or mark-read a conversation', async () => {
  const { a, b } = await mkConnectedPair('chx');
  const outsider = await mkUser('chxout');
  const conv = await api('POST', '/chat/conversations', a.token, { otherUserId: b.id, contextType: 'student_connect' });
  const id = conv.json['id'] as string;

  assert.equal((await api('GET', `/chat/conversations/${id}/messages`, outsider.token)).status, 404);
  assert.equal((await api('POST', `/chat/conversations/${id}/messages`, outsider.token, { text: 'hi' })).status, 404);
  assert.equal((await api('POST', `/chat/conversations/${id}/read`, outsider.token)).status, 404);
});

test('chat: send creates an unread message, reading flips read_at, blocks stop sending', async () => {
  const { a, b } = await mkConnectedPair('chr');
  const conv = await api('POST', '/chat/conversations', a.token, { otherUserId: b.id, contextType: 'student_connect' });
  const id = conv.json['id'] as string;

  const sent = await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: 'hello' });
  assert.equal(sent.status, 201);
  assert.equal(sent.json['readAt'], null);
  assert.equal((await api('GET', '/chat/unread-count', b.token)).json['count'], 1);
  assert.equal((await api('GET', '/chat/unread-count', a.token)).json['count'], 0);

  assert.equal((await api('POST', `/chat/conversations/${id}/read`, b.token)).status, 200);
  assert.equal((await api('GET', '/chat/unread-count', b.token)).json['count'], 0);
  const msgs = await api('GET', `/chat/conversations/${id}/messages`, a.token);
  assert.ok((msgs.json as unknown as Array<{ readAt: string | null }>)[0]?.readAt);

  await db('student_blocks').insert({ blocker_user_id: b.id, blocked_user_id: a.id });
  assert.equal((await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: 'again' })).status, 403);
});

test('chat: videos and documents are private, validated by content, and removed with the message', async () => {
  const { a, b } = await mkConnectedPair('chf');
  const outsider = await mkUser('chfout');
  const conv = await api('POST', '/chat/conversations', a.token, { otherUserId: b.id, contextType: 'student_connect' });
  const id = conv.json['id'] as string;

  const upload = (token: string, bytes: Buffer, mime: string, name: string) => {
    const form = new FormData();
    form.append('file', new Blob([new Uint8Array(bytes)], { type: mime }), name);
    return api('POST', '/chat/uploads', token, undefined, form);
  };
  const pdf = Buffer.concat([Buffer.from('%PDF-1.4\n'), Buffer.alloc(200, 0x20)]);
  const mp4 = Buffer.concat([Buffer.from([0, 0, 0, 24]), Buffer.from('ftypisom'), Buffer.alloc(64)]);

  // Spoofed type: an executable-looking blob claiming to be a PDF is refused, as is a disallowed MIME.
  assert.equal((await upload(a.token, Buffer.from('MZ not a pdf'), 'application/pdf', 'x.pdf')).status, 400);
  assert.equal((await upload(a.token, pdf, 'text/html', 'x.html')).status, 400);

  const doc = await upload(a.token, pdf, 'application/pdf', 'report.pdf');
  assert.equal(doc.status, 201, JSON.stringify(doc.json));
  assert.equal(doc.json['type'], 'file');
  const video = await upload(a.token, mp4, 'video/mp4', 'clip.mp4');
  assert.equal(video.status, 201, JSON.stringify(video.json));
  assert.equal(video.json['type'], 'video');

  // Bob can't attach Alice's upload; Alice can't claim it is a different kind.
  const stolen = await api('POST', `/chat/conversations/${id}/messages`, b.token,
    { text: '', attachment: { type: 'file', url: doc.json['url'] } });
  assert.equal(stolen.status, 400);
  const wrongKind = await api('POST', `/chat/conversations/${id}/messages`, a.token,
    { text: '', attachment: { type: 'video', url: doc.json['url'] } });
  assert.equal(wrongKind.status, 400);

  const sent = await api('POST', `/chat/conversations/${id}/messages`, a.token,
    { text: '', attachment: { type: 'file', url: doc.json['url'], name: 'report.pdf' } });
  assert.equal(sent.status, 201, JSON.stringify(sent.json));
  const att = sent.json['attachment'] as { url: string; type: string; size: number; mime: string };
  assert.equal(att.type, 'file');
  assert.equal(att.mime, 'application/pdf');
  assert.equal(att.size, pdf.length);
  assert.match(att.url, /^\/api\/chat\/attachments\/.+\?token=/);
  // The one file can't be attached to a second message.
  assert.equal((await api('POST', `/chat/conversations/${id}/messages`, a.token,
    { text: '', attachment: { type: 'file', url: doc.json['url'] } })).status, 409);
  // The inbox preview names the file.
  assert.match(String((await api('GET', `/chat/conversations/${id}`, b.token)).json['lastMessagePreview']), /report\.pdf/);

  // Streaming needs the signed token; a token for another message (or none) gets 404.
  assert.equal((await fetch(`${base}${att.url}`)).status, 200);
  const messageId = sent.json['id'] as string;
  assert.equal((await fetch(`${base}/api/chat/attachments/${messageId}`)).status, 404);
  assert.equal((await fetch(`${base}/api/chat/attachments/${messageId}?token=nope`)).status, 404);

  // Outsiders never get a tokenised URL (history is participant-only).
  assert.equal((await api('GET', `/chat/conversations/${id}/messages`, outsider.token)).status, 404);

  // Deleting the message removes the file.
  const stored = (await db('upload_ownership').where({ path: doc.json['url'] as string }).first()) as { path: string };
  assert.ok(stored);
  assert.equal((await api('DELETE', `/chat/conversations/${id}/messages/${messageId}`, a.token)).status, 200);
  assert.equal((await fetch(`${base}${att.url}`)).status, 404);

  // Videos send too, and a pending message request still blocks attachments.
  const sentVideo = await api('POST', `/chat/conversations/${id}/messages`, a.token,
    { text: 'look', attachment: { type: 'video', url: video.json['url'], name: 'clip.mp4' } });
  assert.equal(sentVideo.status, 201, JSON.stringify(sentVideo.json));
  assert.equal((sentVideo.json['attachment'] as { type: string }).type, 'video');
  assert.equal((sentVideo.json['attachment'] as { thumbnail: unknown }).thumbnail, null, 'an undecodable video simply has no preview');
});

test('chat: unsent private uploads are swept, sent ones are kept', async () => {
  const { a, b } = await mkConnectedPair('chsweep');
  const conv = await api('POST', '/chat/conversations', a.token, { otherUserId: b.id, contextType: 'student_connect' });
  const id = conv.json['id'] as string;
  const pdf = Buffer.concat([Buffer.from('%PDF-1.4\n'), Buffer.alloc(100, 0x20)]);
  const up = async () => {
    const form = new FormData();
    form.append('file', new Blob([new Uint8Array(pdf)], { type: 'application/pdf' }), 's.pdf');
    return (await api('POST', '/chat/uploads', a.token, undefined, form)).json['url'] as string;
  };
  const sentRef = await up();
  const orphanRef = await up();
  const freshRef = await up();
  assert.equal((await api('POST', `/chat/conversations/${id}/messages`, a.token,
    { text: '', attachment: { type: 'file', url: sentRef, name: 's.pdf' } })).status, 201);

  // Age two of them past the cutoff; `freshRef` stays young.
  const fs = await import('fs');
  const { chatFilePath, chatFileFromRef, sweepOrphanChatUploads } = await import('../src/services/chat-storage.service');
  const old = new Date(Date.now() - 48 * 3600 * 1000);
  for (const r of [sentRef, orphanRef]) fs.utimesSync(chatFilePath(chatFileFromRef(r)!), old, old);

  await sweepOrphanChatUploads(24);
  assert.ok(fs.existsSync(chatFilePath(chatFileFromRef(sentRef)!)), 'a file attached to a message is kept');
  assert.ok(fs.existsSync(chatFilePath(chatFileFromRef(freshRef)!)), 'a recent upload may still be about to be sent');
  assert.ok(!fs.existsSync(chatFilePath(chatFileFromRef(orphanRef)!)), 'an old unsent upload is removed');
  assert.equal(await db('upload_ownership').where({ path: orphanRef }).first(), undefined);
  // The swept reference can no longer be attached.
  assert.equal((await api('POST', `/chat/conversations/${id}/messages`, a.token,
    { text: '', attachment: { type: 'file', url: orphanRef } })).status, 400);
});

test('chat: links refresh on demand, UTF-8 names survive, chat photos are cleaned up', async () => {
  const { a, b } = await mkConnectedPair('chp');
  const outsider = await mkUser('chpout');
  const conv = await api('POST', '/chat/conversations', a.token, { otherUserId: b.id, contextType: 'student_connect' });
  const id = conv.json['id'] as string;
  const fs = await import('fs');
  const { UPLOADS_BASE } = await import('../src/services/upload-storage.service');
  const { sweepOrphanChatUploads } = await import('../src/services/chat-storage.service');

  // A Tamil file name is stored and returned intact.
  const pdf = Buffer.concat([Buffer.from('%PDF-1.4\n'), Buffer.alloc(100, 0x20)]);
  const form = new FormData();
  form.append('file', new Blob([new Uint8Array(pdf)], { type: 'application/pdf' }), 'அறிக்கை.pdf');
  const up = await api('POST', '/chat/uploads', a.token, undefined, form);
  assert.equal(up.json['name'], 'அறிக்கை.pdf');
  const sent = await api('POST', `/chat/conversations/${id}/messages`, a.token,
    { text: '', attachment: { type: 'file', url: up.json['url'], name: up.json['name'] } });
  const messageId = sent.json['id'] as string;

  // The recipient can mint a fresh link; an outsider cannot.
  const fresh = await api('GET', `/chat/messages/${messageId}/attachment`, b.token);
  assert.equal(fresh.status, 200);
  assert.equal((await fetch(`${base}${fresh.json['url']}`)).status, 200);
  assert.equal((await api('GET', `/chat/messages/${messageId}/attachment`, outsider.token)).status, 404);

  // A chat photo: removed with its message, kept while another message still uses the same file.
  const png = await sharp({ create: { width: 32, height: 32, channels: 3, background: '#f00' } }).png().toBuffer();
  const photo = async () => {
    const f = new FormData();
    f.append('file', new Blob([new Uint8Array(png)], { type: 'image/png' }), 'p.png');
    f.append('folder', 'chat');
    return (await api('POST', '/upload', a.token, undefined, f)).json['path'] as string;
  };
  const abs = (ref: string) => `${UPLOADS_BASE}/${ref.slice('/uploads/'.length)}`;
  const p1 = await photo();
  const m1 = await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: '', attachment: { type: 'image', url: p1 } });
  const m2 = await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: '', attachment: { type: 'image', url: p1 } });
  await api('DELETE', `/chat/conversations/${id}/messages/${m1.json['id']}`, a.token);
  assert.ok(fs.existsSync(abs(p1)), 'still used by the second message');
  await api('DELETE', `/chat/conversations/${id}/messages/${m2.json['id']}`, a.token);
  assert.ok(!fs.existsSync(abs(p1)), 'removed once no message uses it');

  // An old unsent photo is swept; a recent one is not.
  const oldPhoto = await photo();
  const newPhoto = await photo();
  const past = new Date(Date.now() - 48 * 3600 * 1000);
  fs.utimesSync(abs(oldPhoto), past, past);
  await sweepOrphanChatUploads(24);
  assert.ok(!fs.existsSync(abs(oldPhoto)));
  assert.ok(fs.existsSync(abs(newPhoto)));
});

test('chat: a video gets a preview frame when ffmpeg is available', async (t) => {
  const { execFile } = await import('child_process');
  const os = await import('os');
  const path = await import('path');
  const fs = await import('fs');
  const { env } = await import('../src/config/env');
  const sample = path.join(os.tmpdir(), `chat-thumb-${Date.now()}.mp4`);
  const made = await new Promise<boolean>((resolve) => {
    execFile(env.FFMPEG_PATH, ['-y', '-f', 'lavfi', '-i', 'testsrc=duration=1:size=320x240:rate=10', '-pix_fmt', 'yuv420p', sample],
      { windowsHide: true }, (err) => resolve(!err));
  });
  if (!made) { t.skip('ffmpeg is not installed'); return; }

  const { a, b } = await mkConnectedPair('chth');
  const conv = await api('POST', '/chat/conversations', a.token, { otherUserId: b.id, contextType: 'student_connect' });
  const form = new FormData();
  form.append('file', new Blob([new Uint8Array(fs.readFileSync(sample))], { type: 'video/mp4' }), 'clip.mp4');
  const up = await api('POST', '/chat/uploads', a.token, undefined, form);
  assert.equal(up.status, 201, JSON.stringify(up.json));
  const sent = await api('POST', `/chat/conversations/${conv.json['id']}/messages`, a.token,
    { text: '', attachment: { type: 'video', url: up.json['url'], name: 'clip.mp4' } });
  const thumb = (sent.json['attachment'] as { thumbnail: string | null }).thumbnail;
  assert.match(thumb ?? '', /^data:image\/jpeg;base64,/);
  // It comes back with the history too, and is dropped with the message.
  const history = await api('GET', `/chat/conversations/${conv.json['id']}/messages`, b.token);
  assert.match((history.json as unknown as Array<{ attachment: { thumbnail: string } }>)[0].attachment.thumbnail, /^data:image/);
  fs.unlinkSync(sample);
});

test('chat sockets: message and read receipt arrive live, outsiders receive nothing', async () => {
  const { io: connect } = await import('socket.io-client');
  const { createSocketIOServer } = await import('../src/services/notifications.gateway');
  const { initChatGateway } = await import('../src/modules/chat/chat.gateway');
  const http = await import('http');

  const { a, b } = await mkConnectedPair('chws');
  const outsider = await mkUser('chwsout');
  const conv = await api('POST', '/chat/conversations', a.token, { otherUserId: b.id, contextType: 'student_connect' });
  const convId = conv.json['id'] as string;

  const httpServer = http.createServer();
  initChatGateway(createSocketIOServer(httpServer));
  await new Promise<void>((r) => httpServer.listen(0, r));
  const url = `http://127.0.0.1:${(httpServer.address() as AddressInfo).port}/chat`;

  const open = (token: string) => new Promise<ReturnType<typeof connect>>((resolve, reject) => {
    const s = connect(url, { auth: { token }, transports: ['websocket'] });
    s.once('connect', () => resolve(s));
    s.once('connect_error', reject);
  });
  const sockA = await open(a.token);
  const sockB = await open(b.token);
  const sockOut = await open(outsider.token);
  const outsiderEvents: string[] = [];
  sockOut.onAny((e) => outsiderEvents.push(e));

  try {
    const gotMessage = new Promise<{ text: string; deliveredAt: string | null }>((r) => sockB.once('chat:message', r));
    const sentAck = await sockA.emitWithAck('chat:send', { conversationId: convId, text: 'live hello' });
    assert.equal(sentAck.ok, true);
    const received = await gotMessage;
    assert.equal(received.text, 'live hello');
    assert.ok(received.deliveredAt, 'recipient was online, so the message is delivered');

    const gotRead = new Promise<{ readerId: string }>((r) => sockA.once('chat:read', r));
    assert.equal((await sockB.emitWithAck('chat:read', { conversationId: convId })).ok, true);
    assert.equal((await gotRead).readerId, b.id);

    const denied = await sockOut.emitWithAck('chat:send', { conversationId: convId, text: 'intrude' });
    assert.equal(denied.ok, false);
    assert.deepEqual(outsiderEvents, []);

    // Offline recipient: the message stays undelivered until they reconnect, then the sender is told.
    sockB.close();
    await new Promise((r) => setTimeout(r, 300));
    const offlineAck = await sockA.emitWithAck('chat:send', { conversationId: convId, text: 'while you were away' });
    assert.equal(offlineAck.ok, true);
    assert.equal((offlineAck.data as { deliveredAt: string | null }).deliveredAt, null);
    const gotDelivered = new Promise<{ conversationId: string }>((r) => sockA.once('chat:delivered', r));
    const sockB2 = await open(b.token);
    try {
      assert.equal((await gotDelivered).conversationId, convId);
    } finally {
      sockB2.close();
    }
  } finally {
    sockA.close(); sockB.close(); sockOut.close();
    await new Promise((r) => httpServer.close(r));
  }
});

test('chat: any two active members can chat directly; self, inactive and blocked targets are refused', async () => {
  const a = await mkUser('chda');
  const b = await mkUser('chdb');
  const inactive = await mkUser('chdi', { is_active: false });

  const started = await api('POST', '/chat/conversations', a.token, { otherUserId: b.id });
  assert.equal(started.status, 200);
  assert.equal((started.json['otherUser'] as { id: string }).id, b.id);
  const again = await api('POST', '/chat/conversations', b.token, { otherUserId: a.id, contextType: 'direct' });
  assert.equal(again.json['id'], started.json['id'], 'one conversation per pair');

  const id = started.json['id'] as string;
  assert.equal((await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: 'hi there' })).status, 201);
  assert.equal((await api('GET', '/chat/conversations', b.token)).json instanceof Array, true);

  assert.equal((await api('POST', '/chat/conversations', a.token, { otherUserId: a.id })).status, 400);
  assert.equal((await api('POST', '/chat/conversations', a.token, { otherUserId: inactive.id })).status, 404);

  assert.ok((await api('POST', `/users/blocks/${b.id}`, a.token)).status < 300);
  assert.equal((await api('POST', `/chat/conversations/${id}/messages`, b.token, { text: 'still there?' })).status, 403);
  const c = await mkUser('chdc');
  await api('POST', `/users/blocks/${c.id}`, a.token);
  assert.equal((await api('POST', '/chat/conversations', c.token, { otherUserId: a.id })).status, 403);
});

test('chat requests: first message waits for accept, replying accepts, decline refuses, block from thread', async () => {
  type Row = { id: string; requestStatus: string; requestedByMe: boolean };
  const list = async (t: string, box: string) => (await api('GET', `/chat/conversations?box=${box}`, t)).json as unknown as Row[];

  // A -> B: one text message allowed, then locked; B sees it only under Requests and without a badge.
  const a = await mkUser('rqa');
  const b = await mkUser('rqb');
  const id = (await api('POST', '/chat/conversations', a.token, { otherUserId: b.id })).json['id'] as string;
  assert.equal((await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: 'hello' })).status, 201);
  assert.equal((await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: 'hello?' })).status, 409);
  assert.equal((await list(b.token, 'requests')).some((c) => c.id === id), true);
  assert.equal((await list(b.token, 'inbox')).some((c) => c.id === id), false);
  assert.equal((await list(a.token, 'inbox')).find((c) => c.id === id)?.requestStatus, 'PENDING');
  const unread = (await api('GET', '/chat/unread-count', b.token)).json;
  assert.equal(unread['count'], 0);
  assert.equal(unread['requestCount'], 1);
  assert.equal((await api('POST', `/chat/conversations/${id}/accept`, a.token)).status, 409, 'the requester cannot accept');

  // B replying accepts implicitly.
  assert.equal((await api('POST', `/chat/conversations/${id}/messages`, b.token, { text: 'hi' })).status, 201);
  assert.equal((await list(b.token, 'inbox')).find((c) => c.id === id)?.requestStatus, 'ACCEPTED');
  assert.equal((await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: 'thanks' })).status, 201);

  // C -> D, declined: C is refused, D's list is clean, D writing to C re-opens it.
  const c = await mkUser('rqc');
  const d = await mkUser('rqd');
  const id2 = (await api('POST', '/chat/conversations', c.token, { otherUserId: d.id })).json['id'] as string;
  await api('POST', `/chat/conversations/${id2}/messages`, c.token, { text: 'yo' });
  assert.equal((await api('POST', `/chat/conversations/${id2}/decline`, d.token)).status, 200);
  assert.equal((await api('POST', `/chat/conversations/${id2}/messages`, c.token, { text: 'again' })).status, 403);
  assert.equal((await list(d.token, 'requests')).length, 0);
  assert.equal((await api('POST', '/chat/conversations', d.token, { otherUserId: c.id })).json['requestStatus'], 'ACCEPTED');

  // E -> F, F blocks from the thread: E can no longer send; F can unblock.
  const e = await mkUser('rqe');
  const f = await mkUser('rqf');
  const id3 = (await api('POST', '/chat/conversations', e.token, { otherUserId: f.id })).json['id'] as string;
  await api('POST', `/chat/conversations/${id3}/messages`, e.token, { text: 'spam' });
  assert.ok((await api('POST', `/chat/conversations/${id3}/block`, f.token)).status < 300);
  assert.equal((await api('POST', `/chat/conversations/${id3}/messages`, e.token, { text: 'more' })).status, 403);
  assert.equal((await list(f.token, 'requests')).length, 0);
  assert.ok((await api('DELETE', `/chat/conversations/${id3}/block`, f.token)).status < 300);
});

test('chat: uppercase ids are normalised, sends are idempotent by clientId, edit/delete and cursors work', async () => {
  const a = await mkUser('idxa');
  const b = await mkUser('idxb');

  const started = await api('POST', '/chat/conversations', a.token, { otherUserId: b.id.toUpperCase() });
  assert.equal(started.status, 200, 'uppercase otherUserId must not 500');
  assert.equal((await api('POST', '/chat/conversations', a.token, { otherUserId: a.id.toUpperCase() })).status, 400);
  const id = started.json['id'] as string;
  assert.equal((await api('POST', `/chat/conversations/${id}/accept`, b.token)).status, 200);

  const m1 = await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: 'one', clientId: 'client-key-0001' });
  const retry = await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: 'one', clientId: 'client-key-0001' });
  assert.equal(m1.status, 201);
  assert.equal(retry.json['id'], m1.json['id'], 'a retried send returns the stored message');
  const m2 = await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: 'two' });
  const m3 = await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: 'three' });

  type Msg = { id: string; text: string };
  const all = (await api('GET', `/chat/conversations/${id}/messages`, b.token)).json as unknown as Msg[];
  assert.deepEqual(all.map((m) => m.text), ['one', 'two', 'three']);
  const older = (await api('GET', `/chat/conversations/${id}/messages?beforeId=${m3.json['id']}`, b.token)).json as unknown as Msg[];
  assert.deepEqual(older.map((m) => m.text), ['one', 'two']);
  const newer = (await api('GET', `/chat/conversations/${id}/messages?afterId=${m1.json['id']}`, b.token)).json as unknown as Msg[];
  assert.deepEqual(newer.map((m) => m.text), ['two', 'three']);

  const edited = await api('PATCH', `/chat/conversations/${id}/messages/${m2.json['id']}`, a.token, { text: 'two!' });
  assert.equal(edited.status, 200);
  assert.equal(edited.json['text'], 'two!');
  assert.equal((await api('PATCH', `/chat/conversations/${id}/messages/${m2.json['id']}`, b.token, { text: 'hack' })).status, 404);

  assert.equal((await api('GET', '/chat/unread-count', b.token)).json['count'], 3);
  assert.equal((await api('DELETE', `/chat/conversations/${id}/messages/${m3.json['id']}`, a.token)).status, 200);
  assert.equal((await api('GET', '/chat/unread-count', b.token)).json['count'], 2, 'deleted messages are not unread');
  const row = await db('chat_messages').where({ id: m3.json['id'] as string }).first();
  assert.equal(row.attachment_url, null);

  // Blocks: no editing, and an inactive sender is refused even though the conversation exists.
  assert.ok((await api('POST', `/users/blocks/${b.id}`, a.token)).status < 300);
  assert.equal((await api('PATCH', `/chat/conversations/${id}/messages/${m2.json['id']}`, a.token, { text: 'blocked edit' })).status, 403);
  await db('users').where({ id: b.id }).update({ is_active: false });
  const c = await mkUser('idxc');
  const conv2 = await api('POST', '/chat/conversations', c.token, { otherUserId: a.id });
  await db('users').where({ id: c.id }).update({ is_active: false });
  // REST may stop it at authenticate (401/403); the service check is what protects already-open sockets.
  const ghost = await api('POST', `/chat/conversations/${conv2.json['id']}/messages`, c.token, { text: 'ghost' });
  assert.ok([401, 403].includes(ghost.status), `inactive sender got ${ghost.status}`);
});

test('chat: mute and hide are per user, hidden conversations return on a new message, messages can be reported by the recipient only', async () => {
  const a = await mkUser('setxa');
  const b = await mkUser('setxb');
  const outsider = await mkUser('setxo');
  const started = await api('POST', '/chat/conversations', a.token, { otherUserId: b.id });
  const id = started.json['id'] as string;
  assert.equal((await api('POST', `/chat/conversations/${id}/accept`, b.token)).status, 200);
  const sent = await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: 'report me' });
  type Row = { id: string; muted: boolean; unreadCount: number };
  const inbox = async (t: string) => (await api('GET', '/chat/conversations', t)).json as unknown as Row[];

  assert.equal((await api('PUT', `/chat/conversations/${id}/mute`, b.token, { muted: true })).status, 200);
  assert.equal((await inbox(b.token)).find((c) => c.id === id)?.muted, true);
  assert.equal((await inbox(a.token)).find((c) => c.id === id)?.muted, false, 'mute is per user');
  assert.equal((await api('PUT', `/chat/conversations/${id}/mute`, outsider.token, { muted: true })).status, 404);

  assert.equal((await api('DELETE', `/chat/conversations/${id}`, b.token)).status, 200);
  assert.equal((await inbox(b.token)).some((c) => c.id === id), false, 'hidden from my inbox');
  assert.equal((await inbox(a.token)).some((c) => c.id === id), true, 'still in the other inbox');
  assert.equal((await api('GET', '/chat/unread-count', b.token)).json['count'], 0, 'hiding clears the badge');
  await api('POST', `/chat/conversations/${id}/messages`, a.token, { text: 'back again' });
  assert.equal((await inbox(b.token)).some((c) => c.id === id), true, 'a newer message brings it back');

  const target = { targetType: 'CHAT_MESSAGE', targetId: sent.json['id'], reason: 'HARASSMENT' };
  assert.equal((await api('POST', '/reports', outsider.token, target)).status, 404, 'outsiders cannot report it');
  assert.equal((await api('POST', '/reports', a.token, target)).status, 404, 'the sender cannot report their own message');
  assert.ok((await api('POST', '/reports', b.token, target)).status < 300, 'the recipient can');
});

test('member lookup returns only public fields and hides inactive members', async () => {
  const viewer = await mkUser('mlv');
  const member = await mkUser('mlm');
  const hidden = await mkUser('mlh', { is_active: false });

  const ok = await api('GET', `/users/members/${member.id}`, viewer.token);
  assert.equal(ok.status, 200);
  assert.equal(ok.json['id'], member.id);
  for (const k of ['email', 'password', 'phoneNumber', 'role']) assert.equal(k in ok.json, false, `${k} must not leak`);

  assert.equal((await api('GET', `/users/members/${hidden.id}`, viewer.token)).status, 404);
  assert.equal((await api('GET', '/users/members/not-a-uuid', viewer.token)).status, 400);
});

test('public profile: rich allow-list, self view, block pairs look missing', async () => {
  const viewer = await mkUser('ppv');
  const member = await mkUser('ppm', { bio: 'Hello world', company: 'Acme', interests: ['music'], phone_no: '+15550000001' });

  const ok = await api('GET', `/users/members/${member.id}`, viewer.token);
  assert.equal(ok.status, 200);
  assert.equal(ok.json['bio'], 'Hello world');
  assert.equal(ok.json['company'], 'Acme');
  assert.deepEqual(ok.json['interests'], ['music']);
  assert.equal(ok.json['isSelf'], false);
  assert.equal(ok.json['isBlockedByMe'], false);
  assert.deepEqual(ok.json['stats'], { posts: 0, communities: 0, businesses: 0, followers: 0, following: 0, jobs: 0 });
  for (const k of ['email', 'password', 'phoneNo', 'phone_no', 'whatsappNo', 'pincode', 'role', 'lastActiveAt', 'profileCompletion']) {
    assert.equal(k in ok.json, false, `${k} must not leak`);
  }
  assert.doesNotMatch(JSON.stringify(ok.json), /15550000001/);

  assert.equal((await api('GET', `/users/members/${viewer.id}`, viewer.token)).json['isSelf'], true);

  // A block in either direction hides the profile (and its sub-resources) from both sides.
  assert.ok((await api('POST', `/users/blocks/${member.id}`, viewer.token)).status < 300);
  assert.equal((await api('GET', `/users/members/${member.id}`, viewer.token)).status, 404);
  assert.equal((await api('GET', `/users/members/${viewer.id}`, member.token)).status, 404);
  assert.equal((await api('GET', `/users/members/${member.id}/activity`, viewer.token)).status, 404);
  assert.equal((await api('GET', `/users/members/${member.id}/communities`, viewer.token)).status, 404);
});

test('public profile: posts filter, communities and activity respect visibility', async () => {
  const author = await mkUser('ppa');
  const viewer = await mkUser('ppb');
  const pub = await mkCommunity(author.id, { status: 'APPROVED', is_active: true, is_global: true, is_private: false });
  const priv = await mkCommunity(author.id, { status: 'APPROVED', is_active: true, is_global: false, is_private: true, country: 'Nowhereland' });
  await db('community_members').insert([{ community_id: pub, user_id: author.id }, { community_id: priv, user_id: author.id }]);

  const [shown] = await db('posts').insert({ content: 'with media', community_id: pub, user_id: author.id, status: 'APPROVED', images: ['/uploads/x.png'] }).returning(['id']);
  await db('posts').insert({ content: 'plain text', community_id: pub, user_id: author.id, status: 'APPROVED' });
  await db('posts').insert({ content: 'still pending', community_id: pub, user_id: author.id, status: 'PENDING' });
  await db('posts').insert({ content: 'secret private post', community_id: priv, user_id: author.id, status: 'APPROVED' });
  await db('comments').insert({ post_id: shown.id, user_id: author.id, content: 'my comment' });

  const posts = await api('GET', `/posts?userId=${author.id}`, viewer.token);
  assert.equal(posts.status, 200);
  const text = JSON.stringify(posts.json);
  assert.match(text, /with media/);
  assert.match(text, /plain text/);
  assert.doesNotMatch(text, /still pending/);
  assert.doesNotMatch(text, /secret private post/);

  const media = await api('GET', `/posts?userId=${author.id}&hasMedia=true`, viewer.token);
  assert.deepEqual((media.json['data'] as Array<{ content: string }>).map((p) => p.content), ['with media']);

  const comms = await api('GET', `/users/members/${author.id}/communities`, viewer.token);
  assert.equal(comms.status, 200);
  const commIds = (comms.json['data'] as Array<{ id: string }>).map((c) => c.id);
  assert.ok(commIds.includes(pub));
  assert.equal(commIds.includes(priv), false, 'private community must not leak');

  const activity = await api('GET', `/users/members/${author.id}/activity`, viewer.token);
  assert.equal(activity.status, 200);
  const types = (activity.json['data'] as Array<{ type: string }>).map((a) => a.type);
  assert.ok(types.includes('POST') && types.includes('COMMENT') && types.includes('JOINED'));
  assert.doesNotMatch(JSON.stringify(activity.json), /secret private post|still pending/);

  const profile = await api('GET', `/users/members/${author.id}`, viewer.token);
  assert.deepEqual(profile.json['stats'], { posts: 2, communities: 1, businesses: 0, followers: 0, following: 0, jobs: 0 });
});

test('community sockets: posts, comments and likes arrive live to members; outsiders and PENDING posts stay private', async () => {
  const { io: connect } = await import('socket.io-client');
  const { createSocketIOServer } = await import('../src/services/notifications.gateway');
  const { initCommunityGateway } = await import('../src/modules/posts/community.gateway');
  const http = await import('http');

  const admin = await mkUser('cmadmin', { role: 'ADMIN' });
  const a = await mkUser('cma');
  const b = await mkUser('cmb');
  const outsider = await mkUser('cmout');
  const communityId = await mkCommunity(admin.id, { status: 'APPROVED', is_active: true, is_global: false, is_private: false });
  await db('community_members').insert([{ user_id: a.id, community_id: communityId }, { user_id: b.id, community_id: communityId }]);

  const httpServer = http.createServer();
  initCommunityGateway(createSocketIOServer(httpServer));
  await new Promise<void>((r) => httpServer.listen(0, r));
  const url = `http://127.0.0.1:${(httpServer.address() as AddressInfo).port}/community`;
  const open = (token: string) => new Promise<ReturnType<typeof connect>>((resolve, reject) => {
    const s = connect(url, { auth: { token }, transports: ['websocket'] });
    s.once('connect', () => resolve(s));
    s.once('connect_error', reject);
  });
  const sockA = await open(a.token);
  const sockB = await open(b.token);
  const sockAdmin = await open(admin.token);
  const sockOut = await open(outsider.token);
  const outsiderEvents: string[] = [];
  sockOut.onAny((e) => outsiderEvents.push(e));
  const bEvents: string[] = [];
  sockB.onAny((e) => bEvents.push(e));

  try {
    assert.equal((await sockB.emitWithAck('community:join', { id: communityId })).ok, true);
    assert.equal((await sockOut.emitWithAck('community:join', { id: communityId })).ok, false, 'non-member cannot watch the feed');
    assert.equal((await sockB.emitWithAck('community:join', { id: 'not-a-uuid' })).ok, false);

    // Admin post is auto-approved: members see it live.
    const gotCreated = new Promise<{ post: { id: string; content: string } }>((r) => sockB.once('post:created', r));
    const made = await api('POST', '/posts', admin.token, { content: 'hello realtime world', communityId });
    assert.equal(made.status, 201);
    const postId = made.json['id'] as string;
    assert.equal((await gotCreated).post.id, postId);

    // Comments: only sockets in the post room get them, with the new count.
    assert.equal((await sockB.emitWithAck('post:join', { id: postId })).ok, true);
    assert.equal((await sockOut.emitWithAck('post:join', { id: postId })).ok, false);
    const gotComment = new Promise<{ comment: { content: string }; commentCount: number }>((r) => sockB.once('comment:created', r));
    const gotCount = new Promise<{ commentCount: number }>((r) => sockB.once('post:comments', r));
    const c = await api('POST', `/posts/${postId}/comments`, a.token, { content: 'live comment' });
    assert.equal(c.status, 201);
    const live = await gotComment;
    assert.equal(live.comment.content, 'live comment');
    assert.equal(live.commentCount, 1);
    assert.equal((await gotCount).commentCount, 1);

    const gotDeleted = new Promise<{ commentId: string; commentCount: number }>((r) => sockB.once('comment:deleted', r));
    assert.equal((await api('DELETE', `/posts/comments/${c.json['id']}`, a.token)).status, 200);
    const del = await gotDeleted;
    assert.equal(del.commentId, c.json['id']);
    assert.equal(del.commentCount, 0);

    // Likes carry the count and who did it.
    const gotLike = new Promise<{ likeCount: number; actorId: string }>((r) => sockB.once('post:likes', r));
    assert.ok((await api('POST', `/posts/${postId}/like`, a.token)).status < 300);
    const like = await gotLike;
    assert.equal(like.likeCount, 1);
    assert.equal(like.actorId, a.id);

    // A member's post is PENDING: admins hear about it, the community does not.
    bEvents.length = 0;
    const gotPending = new Promise<{ post: { id: string } }>((r) => sockAdmin.once('post:pending', r));
    const pending = await api('POST', '/posts', a.token, { content: 'needs approval please', communityId });
    assert.equal(pending.status, 201);
    assert.equal((await gotPending).post.id, pending.json['id']);
    await new Promise((r) => setTimeout(r, 200));
    assert.deepEqual(bEvents.filter((e) => e === 'post:created'), []);

    // Approval publishes it; deleting it removes it from feeds.
    const approved = new Promise<{ post: { id: string } }>((r) => sockB.once('post:created', r));
    assert.equal((await api('PUT', `/posts/${pending.json['id']}/approve`, admin.token)).status, 200);
    assert.equal((await approved).post.id, pending.json['id']);
    const removed = new Promise<{ id: string }>((r) => sockB.once('post:removed', r));
    assert.equal((await api('DELETE', `/posts/${postId}`, admin.token)).status, 200);
    assert.equal((await removed).id, postId);

    assert.deepEqual(outsiderEvents, [], 'outsider received nothing');

    // Leaving the community evicts the live feed subscription.
    assert.ok((await api('POST', `/communities/${communityId}/leave`, b.token)).status < 300);
    await new Promise((r) => setTimeout(r, 200));
    bEvents.length = 0;
    assert.equal((await api('POST', '/posts', admin.token, { content: 'after b left the club', communityId })).status, 201);
    await new Promise((r) => setTimeout(r, 300));
    assert.deepEqual(bEvents, []);
  } finally {
    sockA.close(); sockB.close(); sockAdmin.close(); sockOut.close();
    await new Promise((r) => httpServer.close(r));
  }
});

// ── community group chat ─────────────────────────────────────────────────
// The whole suite shares one client IP and the per-IP API limiter allows 200 requests/minute; the community chat
// tests make many calls, so they start from a fresh budget (test-only: the limiter itself is untouched).
async function freshApiBudget() {
  const { apiLimiter } = await import('../src/middleware/rateLimiter');
  for (const ip of ['127.0.0.1', '::1', '::ffff:127.0.0.1']) await apiLimiter.resetKey(ip);
}
async function mkChatCommunity(ownerId: string, extra: Record<string, unknown> = {}) {
  return mkCommunity(ownerId, { status: 'APPROVED', is_active: true, is_global: true, is_private: false, ...extra });
}
async function addMember(communityId: string, userId: string) {
  await db('community_members').insert({ community_id: communityId, user_id: userId });
}

test('community chat: only members (and admins) can use it; read-only and disabled communities refuse', async () => {
  await freshApiBudget();
  const owner = await mkUser('ccowner');
  const member = await mkUser('ccmember');
  const outsider = await mkUser('ccout');
  const admin = await mkUser('ccadmin', { role: 'ADMIN' });
  const cid = await mkChatCommunity(owner.id);
  await addMember(cid, owner.id);
  await addMember(cid, member.id);

  const sent = await api('POST', `/community-chat/communities/${cid}/messages`, member.token, { text: 'hello room' });
  assert.equal(sent.status, 201);
  assert.equal((sent.json['sender'] as { id: string }).id, member.id);

  assert.equal((await api('GET', `/community-chat/communities/${cid}/messages`, outsider.token)).status, 403);
  assert.equal((await api('POST', `/community-chat/communities/${cid}/messages`, outsider.token, { text: 'x' })).status, 403);
  assert.equal((await api('GET', `/community-chat/communities/${cid}/messages`, admin.token)).status, 200);

  const list = await api('GET', `/community-chat/communities/${cid}/messages`, member.token);
  assert.equal((list.json as unknown as unknown[]).length, 1);

  // The official read-only community has no chat at all.
  const ro = await mkChatCommunity(owner.id, { is_readonly: true });
  await addMember(ro, member.id);
  assert.equal((await api('GET', `/community-chat/communities/${ro}/messages`, member.token)).status, 404);
  assert.equal((await api('GET', `/community-chat/communities/${ro}/state`, member.token)).json['available'], false);

  // Only the owner/admin can switch chat off; members then get 403.
  assert.equal((await api('PUT', `/community-chat/communities/${cid}/settings`, member.token, { chatEnabled: false })).status, 403);
  assert.equal((await api('PUT', `/community-chat/communities/${cid}/settings`, owner.token, { chatEnabled: false })).status, 200);
  assert.equal((await api('GET', `/community-chat/communities/${cid}/messages`, member.token)).status, 403);
  assert.equal((await api('GET', `/community-chat/communities/${cid}/state`, owner.token)).json['isModerator'], true);
  assert.equal((await api('PUT', `/community-chat/communities/${cid}/settings`, owner.token, { chatEnabled: true })).status, 200);
});

test('community chat: replies, mentions, idempotent clientId, edit and moderated delete', async () => {
  await freshApiBudget();
  const owner = await mkUser('cc2owner');
  const a = await mkUser('cc2a');
  const b = await mkUser('cc2b');
  const outsider = await mkUser('cc2out');
  const cid = await mkChatCommunity(owner.id);
  for (const u of [owner, a, b]) await addMember(cid, u.id);
  const url = `/community-chat/communities/${cid}/messages`;

  const first = await api('POST', url, a.token, { text: 'first', clientId: 'client-key-0001' });
  const again = await api('POST', url, a.token, { text: 'first', clientId: 'client-key-0001' });
  assert.equal(first.json['id'], again.json['id'], 'a retried send must not post twice');

  const reply = await api('POST', url, b.token, { text: 'replying', replyToId: first.json['id'], mentionIds: [a.id] });
  assert.equal(reply.status, 201);
  assert.equal((reply.json['replyTo'] as { text: string }).text, 'first');
  assert.deepEqual(reply.json['mentionIds'], [a.id]);

  assert.equal((await api('POST', url, b.token, { text: 'x', mentionIds: [outsider.id] })).status, 400, 'non-members cannot be mentioned');
  assert.equal((await api('POST', url, b.token, { text: 'x', replyToId: '00000000-0000-4000-8000-000000000000' })).status, 404);

  const edited = await api('PATCH', `${url}/${reply.json['id']}`, b.token, { text: 'edited reply' });
  assert.equal(edited.status, 200);
  assert.ok(edited.json['editedAt']);
  assert.equal((await api('PATCH', `${url}/${reply.json['id']}`, a.token, { text: 'hijack' })).status, 404);

  // A member can't delete someone else's message; the owner can, and it is marked as moderated.
  assert.equal((await api('DELETE', `${url}/${first.json['id']}`, b.token)).status, 404);
  const removed = await api('DELETE', `${url}/${first.json['id']}`, owner.token);
  assert.equal(removed.status, 200);
  assert.equal(removed.json['text'], '');
  assert.equal(removed.json['deletedByModerator'], true);
});

test('with CHAT_ENABLED off, chat routes answer 404, /config still answers, and chat notifications are hidden', async () => {
  const { env } = await import('../src/config/env');
  const user = await mkUser('chatflag');
  const saved = env.CHAT_ENABLED;
  try {
    env.CHAT_ENABLED = false;
    assert.equal((await api('GET', '/chat/conversations', user.token)).status, 404);
    assert.equal((await api('GET', '/chat/unread-count', user.token)).status, 404);
    assert.equal((await api('GET', '/community-chat/unread-count', user.token)).status, 404);
    const config = await api('GET', '/chat/config');
    assert.equal(config.status, 200);
    assert.equal(config.json['enabled'], false);

    await db('notifications').insert({ user_id: user.id, type: 'CHAT_MESSAGE', message: 'hidden', is_read: false });
    assert.equal(((await api('GET', '/notifications/unread-count', user.token)).json as { count: number }).count, 0);
    env.CHAT_ENABLED = true;
    assert.equal((await api('GET', '/chat/conversations', user.token)).status, 200);
    assert.equal(((await api('GET', '/notifications/unread-count', user.token)).json as { count: number }).count, 1);
  } finally {
    env.CHAT_ENABLED = saved;
  }
});

test('community chat: unread counts, read cursor, seen-by and mute', async () => {
  await freshApiBudget();
  const owner = await mkUser('cc3owner');
  const a = await mkUser('cc3a');
  const b = await mkUser('cc3b');
  const cid = await mkChatCommunity(owner.id);
  for (const u of [owner, a, b]) await addMember(cid, u.id);
  const base = `/community-chat/communities/${cid}`;
  const byCommunity = async (token: string) =>
    (await api('GET', '/community-chat/unread-count', token)).json['byCommunity'] as Record<string, { unread: number; mentions: number }>;

  const msg = await api('POST', `${base}/messages`, a.token, { text: 'anyone there?', mentionIds: [b.id] });
  const roomB = (await byCommunity(b.token))[cid];
  assert.equal(roomB.unread, 1);
  assert.equal(roomB.mentions, 1);
  // The sender's own message is never unread for them.
  assert.equal((await byCommunity(a.token))[cid], undefined);

  assert.equal((await api('POST', `${base}/read`, b.token)).status, 200);
  assert.equal((await byCommunity(b.token))[cid], undefined);

  const seen = await api('GET', `${base}/messages/${msg.json['id']}/seen`, a.token);
  assert.deepEqual((seen.json as unknown as Array<{ id: string }>).map((m) => m.id), [b.id]);
  // Others can't see who saw a message they did not send.
  assert.equal((await api('GET', `${base}/messages/${msg.json['id']}/seen`, b.token)).status, 404);
  const mine = await api('GET', `${base}/messages`, a.token);
  assert.equal((mine.json as unknown as Array<{ seenCount: number }>)[0].seenCount, 1);

  // Muting removes the room from the badge total.
  assert.equal((await api('PUT', `${base}/mute`, owner.token, { muted: true })).status, 200);
  await api('POST', `${base}/messages`, a.token, { text: 'second' });
  assert.equal((await api('GET', '/community-chat/unread-count', owner.token)).json['count'], 0);
});

test('community chat: removed-from-chat and departed members lose access; owner cannot be removed', async () => {
  await freshApiBudget();
  const owner = await mkUser('cc4owner');
  const a = await mkUser('cc4a');
  const b = await mkUser('cc4b');
  const cid = await mkChatCommunity(owner.id);
  for (const u of [owner, a, b]) await addMember(cid, u.id);
  const base = `/community-chat/communities/${cid}`;

  assert.equal((await api('POST', `${base}/members/${a.id}/chat-ban`, b.token)).status, 403, 'members cannot moderate');
  assert.equal((await api('POST', `${base}/members/${owner.id}/chat-ban`, owner.token)).status, 400);
  assert.equal((await api('POST', `${base}/members/${a.id}/chat-ban`, owner.token)).status, 200);
  assert.equal((await api('POST', `${base}/messages`, a.token, { text: 'still here?' })).status, 403);
  assert.equal((await api('GET', `${base}/messages`, a.token)).status, 403);
  assert.equal((await api('DELETE', `${base}/members/${a.id}/chat-ban`, owner.token)).status, 200);
  assert.equal((await api('POST', `${base}/messages`, a.token, { text: 'back' })).status, 201);

  // Leaving the community closes the chat for that member.
  assert.equal((await api('POST', `/communities/${cid}/leave`, b.token)).status < 300, true);
  assert.equal((await api('GET', `${base}/messages`, b.token)).status, 403);
});

test('community chat sockets: members get messages live, typing and read events; outsiders and leavers get nothing', async () => {
  await freshApiBudget();
  const { io: connect } = await import('socket.io-client');
  const { createSocketIOServer } = await import('../src/services/notifications.gateway');
  const { initChatGateway } = await import('../src/modules/chat/chat.gateway');
  const http = await import('http');

  const owner = await mkUser('cc5owner');
  const a = await mkUser('cc5a');
  const b = await mkUser('cc5b');
  const outsider = await mkUser('cc5out');
  const cid = await mkChatCommunity(owner.id);
  for (const u of [owner, a, b]) await addMember(cid, u.id);

  const httpServer = http.createServer();
  initChatGateway(createSocketIOServer(httpServer));
  await new Promise<void>((r) => httpServer.listen(0, r));
  const url = `http://127.0.0.1:${(httpServer.address() as AddressInfo).port}/chat`;
  const open = (token: string) => new Promise<ReturnType<typeof connect>>((resolve, reject) => {
    const s = connect(url, { auth: { token }, transports: ['websocket'] });
    s.once('connect', () => resolve(s));
    s.once('connect_error', reject);
  });
  const sockA = await open(a.token);
  const sockB = await open(b.token);
  const sockOut = await open(outsider.token);
  const outsiderEvents: string[] = [];
  sockOut.onAny((e) => outsiderEvents.push(e));

  try {
    assert.equal((await sockA.emitWithAck('cchat:join', { communityId: cid })).ok, true);
    assert.equal((await sockB.emitWithAck('cchat:join', { communityId: cid })).ok, true);
    assert.equal((await sockOut.emitWithAck('cchat:join', { communityId: cid })).ok, false);
    assert.equal((await sockOut.emitWithAck('cchat:send', { communityId: cid, text: 'intrude' })).ok, false);

    const gotMessage = new Promise<{ text: string }>((r) => sockB.once('cchat:message', r));
    const ack = await sockA.emitWithAck('cchat:send', { communityId: cid, text: 'live room hello', clientId: 'sock-key-0001' });
    assert.equal(ack.ok, true);
    assert.equal((await gotMessage).text, 'live room hello');

    const gotTyping = new Promise<{ userId: string; typing: boolean }>((r) => sockB.once('cchat:typing', r));
    sockA.emit('cchat:typing', { communityId: cid, typing: true });
    assert.equal((await gotTyping).userId, a.id);

    const gotRead = new Promise<{ readerId: string }>((r) => sockA.once('cchat:read', r));
    assert.equal((await sockB.emitWithAck('cchat:read', { communityId: cid })).ok, true);
    assert.equal((await gotRead).readerId, b.id);

    // After leaving the community, B's socket is evicted from the room and stops receiving.
    assert.equal((await api('POST', `/communities/${cid}/leave`, b.token)).status < 300, true);
    const bEvents: string[] = [];
    sockB.onAny((e) => bEvents.push(e));
    await sockA.emitWithAck('cchat:send', { communityId: cid, text: 'after b left' });
    await new Promise((r) => setTimeout(r, 300));
    assert.deepEqual(bEvents.filter((e) => e === 'cchat:message'), []);
    assert.deepEqual(outsiderEvents, []);
  } finally {
    sockA.close(); sockB.close(); sockOut.close();
    await new Promise((r) => httpServer.close(r));
  }
});
