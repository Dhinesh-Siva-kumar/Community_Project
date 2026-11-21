import db from '../../config/db';
import { AppError } from '../../middleware/errorHandler';
import { truncateText } from '../../common/text';
import { isAdminRole } from '../../common/roles';
import { logAudit } from '../../services/audit.service';
import { sendPushToUser } from '../../services/push.service';
import { assertOwnsUploads } from '../../services/upload-ownership.service';
import {
  CHAT_PRIVATE_PREFIX,
  chatAttachmentUrl,
  deleteChatFile,
} from '../../services/chat-storage.service';
import { assertShareableInChat, countChatShare, sharedReelCards, type SharedReelCard } from '../reels/reels.service';
import * as notificationsService from '../notifications/notifications.service';
import { assertPrivateAttachment, attachmentPreview, removeChatPhotoIfUnused } from '../chat/chat.service';
import { emitToRoom, emitToUser, evictFromRoom, isUserOnline } from '../chat/chat.gateway';
import type { SendCommunityMessageDtoType, ListCommunityMessagesQueryDtoType } from './community-chat.dto';

type Row = Record<string, unknown>;

export interface Actor { id: string; role?: string }
interface Access { community: Row; isAdmin: boolean; isModerator: boolean }

export const chatRoom = (communityId: string): string => `cchat:${communityId}`;

// Group fan-out limits: keep one message from turning into an unbounded number of pushes.
const MAX_PUSH_RECIPIENTS = 2000;
const PUSH_CONCURRENCY = 10;

// ------------------------------------------------------------------
// Authorization
// ------------------------------------------------------------------

/** Loads the community and answers who the actor is in it, without requiring chat to be switched on. */
async function loadCommunity(communityId: string): Promise<Row> {
  const community = await db('communities').where({ id: communityId })
    .first('id', 'name', 'created_by_id', 'status', 'is_active', 'is_readonly', 'chat_enabled') as Row | undefined;
  // The official read-only community (and unapproved/inactive ones) has no chat; same answer as "missing".
  if (!community || community['status'] !== 'APPROVED' || !community['is_active'] || community['is_readonly']) {
    throw new AppError(404, 'Community chat not found', 'COMMUNITY_CHAT_NOT_FOUND');
  }
  return community;
}

/**
 * Every REST and socket action goes through this: community chat is for the community's members
 * (platform admins too), never for people who merely can see the community. Banned members get nothing.
 */
export async function assertCanChat(communityId: string, actor: Actor, opts: { ignoreDisabled?: boolean } = {}): Promise<Access> {
  const community = await loadCommunity(communityId);
  const isAdmin = isAdminRole(actor.role);
  if (!isAdmin) {
    const member = await db('community_members').where({ community_id: communityId, user_id: actor.id }).first('id');
    if (!member) throw new AppError(403, 'Join this community to use its chat', 'NOT_COMMUNITY_MEMBER');
    const settings = await db('community_chat_members').where({ community_id: communityId, user_id: actor.id })
      .first('chat_banned_at') as { chat_banned_at: Date | null } | undefined;
    if (settings?.chat_banned_at) throw new AppError(403, 'You were removed from this community chat', 'CHAT_BANNED');
  }
  if (!community['chat_enabled'] && !opts.ignoreDisabled) {
    throw new AppError(403, 'Chat is turned off for this community', 'CHAT_DISABLED');
  }
  const isModerator = isAdmin || community['created_by_id'] === actor.id;
  return { community, isAdmin, isModerator };
}

/** An open socket outlives the handshake check, so the sender's account is re-verified on every send. */
async function assertActiveAccount(userId: string): Promise<{ displayName: string }> {
  const u = await db('users').where({ id: userId }).first('is_active', 'is_blocked', 'display_name', 'user_name') as
    { is_active: boolean; is_blocked: boolean; display_name: string | null; user_name: string } | undefined;
  if (!u || u.is_blocked || !u.is_active) {
    throw new AppError(403, 'Your account cannot send messages', 'CHAT_SENDER_INACTIVE');
  }
  return { displayName: u.display_name ?? u.user_name };
}

// ------------------------------------------------------------------
// Mapping
// ------------------------------------------------------------------

function mapReply(r: Row | undefined) {
  if (!r) return null;
  const deleted = !!r['deleted_at'];
  return {
    id: r['id'],
    senderId: r['sender_id'],
    senderName: (r['display_name'] as string | null) ?? (r['user_name'] as string | null) ?? null,
    text: deleted ? '' : truncateText(String(r['body'] ?? ''), 120),
    attachmentType: deleted ? null : (r['attachment_type'] ?? null),
    deleted,
  };
}

/** Maps rows for `viewerId`: sender cards, reply snippets, reel cards and the viewer's own "seen by" counts in 4 queries. */
async function mapMessages(rows: Row[], viewerId: string) {
  if (rows.length === 0) return [];
  const mentionedIds = rows.flatMap((r) => (r['deleted_at'] ? [] : ((r['mentions'] as string[] | null) ?? [])));
  // Senders and @mentioned members come from one users query.
  const senderIds = [...new Set([...rows.map((r) => r['sender_id'] as string), ...mentionedIds])];
  const replyIds = [...new Set(rows.map((r) => r['reply_to_id'] as string | null).filter((x): x is string => !!x))];
  const reelIds = rows.map((r) => r['shared_reel_id'] as string | null).filter((x): x is string => !!x);
  const ownIds = rows.filter((r) => r['sender_id'] === viewerId && !r['deleted_at']).map((r) => r['id'] as string);

  const [users, replies, reels, seen] = await Promise.all([
    db('users').whereIn('id', senderIds).select('id', 'display_name', 'user_name', 'avatar') as Promise<Row[]>,
    replyIds.length
      ? db('community_chat_messages as r').leftJoin('users as u', 'u.id', 'r.sender_id').whereIn('r.id', replyIds)
        .select('r.id', 'r.sender_id', 'r.body', 'r.deleted_at', 'r.attachment_type', 'u.display_name', 'u.user_name') as Promise<Row[]>
      : Promise.resolve([] as Row[]),
    reelIds.length ? sharedReelCards(reelIds) : Promise.resolve(undefined),
    ownIds.length
      ? db('community_chat_messages as m')
        .join('community_chat_members as s', function joinSeen() {
          this.on('s.community_id', 'm.community_id').andOn('s.user_id', '<>', 'm.sender_id');
        })
        .whereIn('m.id', ownIds)
        .whereRaw('s.last_read_at >= m.created_at')
        .whereNull('s.chat_banned_at')
        .groupBy('m.id')
        .select('m.id', db.raw('COUNT(s.user_id) AS seen')) as Promise<Array<{ id: string; seen: string | number }>>
      : Promise.resolve([] as Array<{ id: string; seen: string | number }>),
  ]);
  const userById = new Map(users.map((u) => [u['id'] as string, u]));
  const replyById = new Map(replies.map((r) => [r['id'] as string, r]));
  const seenById = new Map(seen.map((s) => [s.id, Number(s.seen)]));

  return rows.map((row) => mapMessage(row, {
    sender: userById.get(row['sender_id'] as string),
    userById,
    reply: row['reply_to_id'] ? replyById.get(row['reply_to_id'] as string) : undefined,
    reels: reels as Map<string, SharedReelCard> | undefined,
    seenCount: seenById.get(row['id'] as string) ?? 0,
  }));
}

function mapMessage(
  row: Row,
  ctx: { sender?: Row; userById?: Map<string, Row>; reply?: Row; reels?: Map<string, SharedReelCard>; seenCount?: number } = {},
) {
  const deleted = !!row['deleted_at'];
  const reelId = deleted ? null : (row['shared_reel_id'] as string | null) ?? null;
  return {
    id: row['id'],
    communityId: row['community_id'],
    senderId: row['sender_id'],
    sender: {
      id: row['sender_id'],
      displayName: (ctx.sender?.['display_name'] as string | null) ?? (ctx.sender?.['user_name'] as string | null) ?? null,
      avatar: (ctx.sender?.['avatar'] as string | null) ?? null,
    },
    text: deleted ? '' : row['body'],
    createdAt: row['created_at'],
    replyToId: deleted ? null : (row['reply_to_id'] ?? null),
    replyTo: deleted || !row['reply_to_id'] ? null : mapReply(ctx.reply),
    mentionIds: deleted ? [] : ((row['mentions'] as string[] | null) ?? []),
    // Names for the @mentions, so clients can highlight them without a lookup.
    mentions: deleted ? [] : ((row['mentions'] as string[] | null) ?? []).map((id) => {
      const u = ctx.userById?.get(id);
      return { id, displayName: (u?.['display_name'] as string | null) ?? (u?.['user_name'] as string | null) ?? null };
    }),
    attachment: row['attachment_url'] && !deleted
      ? {
        url: String(row['attachment_url']).startsWith(CHAT_PRIVATE_PREFIX)
          ? chatAttachmentUrl(row['id'] as string)
          : row['attachment_url'],
        type: row['attachment_type'] ?? 'image',
        name: row['attachment_name'] ?? null,
        size: row['attachment_size'] != null ? Number(row['attachment_size']) : null,
        mime: row['attachment_mime'] ?? null,
        thumbnail: row['attachment_thumb'] ?? null,
      }
      : null,
    sharedReel: reelId ? (ctx.reels?.get(reelId) ?? { id: reelId, available: false }) : null,
    editedAt: row['edited_at'] ?? null,
    deletedAt: row['deleted_at'] ?? null,
    deletedByModerator: !!row['deleted_by_id'] && row['deleted_by_id'] !== row['sender_id'],
    seenCount: ctx.seenCount ?? 0,
    clientId: row['client_message_id'] ?? null,
  };
}

// ------------------------------------------------------------------
// Reading
// ------------------------------------------------------------------

export async function listMessages(actor: Actor, communityId: string, query: ListCommunityMessagesQueryDtoType) {
  await assertCanChat(communityId, actor);

  // (created_at, id) of the cursor message, so equal timestamps are never skipped.
  const cursor = (op: '<' | '>', id: string): [string, string[]] => [
    `(created_at, id) ${op} (SELECT created_at, id FROM community_chat_messages WHERE id = ? AND community_id = ?)`,
    [id, communityId],
  ];
  // Members you blocked (or who blocked you) are hidden from you, like everywhere else in the app.
  const notBlocked = (qb: import('knex').Knex.QueryBuilder): void => {
    qb.whereNotIn('sender_id', db('user_blocks').where('blocker_id', actor.id).select('blocked_id'))
      .whereNotIn('sender_id', db('user_blocks').where('blocked_id', actor.id).select('blocker_id'));
  };

  if (query.afterId) {
    const rows = await db('community_chat_messages')
      .where({ community_id: communityId })
      .modify(notBlocked)
      .whereRaw(...cursor('>', query.afterId))
      .orderBy([{ column: 'created_at', order: 'asc' }, { column: 'id', order: 'asc' }])
      .limit(query.limit) as Row[];
    return mapMessages(rows, actor.id);
  }
  const qb = db('community_chat_messages')
    .where({ community_id: communityId })
    .modify(notBlocked)
    .orderBy([{ column: 'created_at', order: 'desc' }, { column: 'id', order: 'desc' }])
    .limit(query.limit);
  if (query.beforeId) qb.whereRaw(...cursor('<', query.beforeId));
  const rows = await qb as Row[];
  return mapMessages(rows.reverse(), actor.id);
}

/** What the client needs to decide whether to show the Chat tab and which controls to offer. Never throws for "no chat". */
export async function getRoomState(actor: Actor, communityId: string) {
  const community = await db('communities').where({ id: communityId })
    .first('id', 'created_by_id', 'status', 'is_active', 'is_readonly', 'chat_enabled') as Row | undefined;
  const unavailable = { available: false, reason: 'NOT_AVAILABLE' as string, chatEnabled: false, isModerator: false, muted: false, unread: 0, mentions: 0 };
  if (!community || community['status'] !== 'APPROVED' || !community['is_active'] || community['is_readonly']) return unavailable;
  const isAdmin = isAdminRole(actor.role);
  const isModerator = isAdmin || community['created_by_id'] === actor.id;
  const member = await db('community_members').where({ community_id: communityId, user_id: actor.id }).first('joined_at') as
    { joined_at: Date } | undefined;
  if (!member && !isAdmin) return { ...unavailable, reason: 'NOT_MEMBER' };
  const settings = await db('community_chat_members').where({ community_id: communityId, user_id: actor.id })
    .first('muted', 'chat_banned_at', 'last_read_at') as { muted: boolean; chat_banned_at: Date | null; last_read_at: Date | null } | undefined;
  if (settings?.chat_banned_at) return { ...unavailable, reason: 'BANNED' };
  const chatEnabled = !!community['chat_enabled'];
  const counts = chatEnabled && member ? (await unreadByCommunity(actor.id, communityId)).get(communityId) : undefined;
  return {
    available: chatEnabled,
    reason: chatEnabled ? null : 'DISABLED',
    chatEnabled,
    isModerator,
    muted: settings?.muted ?? false,
    unread: counts?.unread ?? 0,
    mentions: counts?.mentions ?? 0,
  };
}

async function unreadByCommunity(userId: string, onlyCommunityId?: string): Promise<Map<string, { unread: number; mentions: number; muted: boolean }>> {
  const rows = await db.raw(
    `SELECT cm.community_id,
            COUNT(m.id) AS unread,
            COUNT(m.id) FILTER (WHERE ? = ANY(m.mentions)) AS mentions,
            COALESCE(s.muted, false) AS muted
       FROM community_members cm
       JOIN communities c ON c.id = cm.community_id
        AND c.is_active = true AND c.status = 'APPROVED' AND c.is_readonly = false AND c.chat_enabled = true
       LEFT JOIN community_chat_members s ON s.community_id = cm.community_id AND s.user_id = cm.user_id
       JOIN community_chat_messages m ON m.community_id = cm.community_id
        AND m.deleted_at IS NULL AND m.sender_id <> cm.user_id
        AND m.created_at > COALESCE(s.last_read_at, cm.joined_at)
      WHERE cm.user_id = ? AND s.chat_banned_at IS NULL ${onlyCommunityId ? 'AND cm.community_id = ?' : ''}
      GROUP BY cm.community_id, s.muted`,
    onlyCommunityId ? [userId, userId, onlyCommunityId] : [userId, userId],
  ) as { rows: Array<{ community_id: string; unread: string; mentions: string; muted: boolean }> };
  return new Map(rows.rows.map((r) => [r.community_id, { unread: Number(r.unread), mentions: Number(r.mentions), muted: r.muted }]));
}

/** Unread badge data: per community, plus a total that skips muted rooms. */
export async function getUnreadCount(userId: string) {
  const map = await unreadByCommunity(userId);
  let total = 0;
  const byCommunity: Record<string, { unread: number; mentions: number; muted: boolean }> = {};
  for (const [id, v] of map) {
    byCommunity[id] = v;
    if (!v.muted) total += v.unread;
  }
  return { count: total, byCommunity };
}

// ------------------------------------------------------------------
// Sending
// ------------------------------------------------------------------

async function validateMentions(communityId: string, authorId: string, mentionIds: string[]): Promise<string[]> {
  const ids = [...new Set(mentionIds)].filter((id) => id !== authorId);
  if (ids.length === 0) return [];
  const found = await db('community_members').where({ community_id: communityId }).whereIn('user_id', ids).pluck('user_id') as string[];
  if (found.length !== ids.length) throw new AppError(400, 'You can only mention members of this community', 'CHAT_BAD_MENTION');
  return ids;
}

export async function sendMessage(actor: Actor, communityId: string, input: SendCommunityMessageDtoType) {
  const { text, attachment, reelId, clientId, replyToId } = input;
  if (!text && !attachment && !reelId) throw new AppError(400, 'Message is empty', 'CHAT_EMPTY_MESSAGE');
  const { community } = await assertCanChat(communityId, actor);
  const sender = await assertActiveAccount(actor.id);

  // A retried send (ack timeout, REST fallback) returns the stored message instead of posting twice.
  if (clientId) {
    const existing = await db('community_chat_messages')
      .where({ community_id: communityId, sender_id: actor.id, client_message_id: clientId }).first() as Row | undefined;
    if (existing) return (await mapMessages([existing], actor.id))[0];
  }

  let meta: { size: number | null; mime: string | null; thumb: string | null } = { size: null, mime: null, thumb: null };
  if (attachment?.type === 'image') await assertOwnsUploads(actor.id, false, attachment.url);
  else if (attachment) meta = await assertPrivateAttachment(actor.id, attachment.url, attachment.type);
  if (reelId) await assertShareableInChat(reelId, actor.id);

  if (replyToId) {
    const target = await db('community_chat_messages').where({ id: replyToId, community_id: communityId }).first('id');
    if (!target) throw new AppError(404, 'The message you are replying to was not found', 'CHAT_REPLY_NOT_FOUND');
  }
  const mentions = await validateMentions(communityId, actor.id, input.mentionIds);

  let row: Row;
  try {
    [row] = await db('community_chat_messages').insert({
      community_id: communityId,
      sender_id: actor.id,
      body: text,
      reply_to_id: replyToId ?? null,
      mentions: db.raw('?::uuid[]', [`{${mentions.join(',')}}`]),
      attachment_url: attachment?.url ?? null,
      attachment_type: attachment ? attachment.type : null,
      attachment_name: attachment?.name ?? null,
      attachment_size: meta.size,
      attachment_mime: meta.mime,
      attachment_thumb: meta.thumb,
      shared_reel_id: reelId ?? null,
      client_message_id: clientId ?? null,
    }).returning('*') as Row[];
  } catch (err) {
    // Lost a race with a concurrent retry of the same clientId: return what the winner stored.
    if (clientId && (err as { code?: string }).code === '23505') {
      const existing = await db('community_chat_messages')
        .where({ community_id: communityId, sender_id: actor.id, client_message_id: clientId }).first() as Row | undefined;
      if (existing) return (await mapMessages([existing], actor.id))[0];
    }
    throw err;
  }

  if (reelId) countChatShare(reelId).catch(() => undefined);
  const [message] = await mapMessages([row], actor.id);
  // Everyone in the room (including the sender's other devices) gets it live.
  emitToRoom(chatRoom(communityId), 'cchat:message', message);
  // The sender has obviously read up to their own message.
  void touchReadCursor(communityId, actor.id, row['id'] as string).catch(() => undefined);

  const preview = text ? truncateText(text, 120, '...') : (reelId ? '🎬 Reel' : attachmentPreview(attachment?.type, attachment?.name));
  void notifyRecipients({
    communityId,
    communityName: String(community['name']),
    senderId: actor.id,
    senderName: sender.displayName,
    messageId: row['id'] as string,
    preview,
    mentions,
  }).catch((err) => console.error('[CommunityChat] notify failed:', err instanceof Error ? err.message : err));
  return message;
}

async function runLimited<T>(items: T[], limit: number, fn: (item: T) => Promise<void>): Promise<void> {
  let next = 0;
  const workers = Array.from({ length: Math.min(limit, items.length) }, async () => {
    while (next < items.length) {
      const item = items[next++];
      await fn(item).catch(() => undefined);
    }
  });
  await Promise.all(workers);
}

/** Mention notifications (in-app + push) and one push per offline, un-muted member that has a registered device. */
async function notifyRecipients(p: {
  communityId: string; communityName: string; senderId: string; senderName: string;
  messageId: string; preview: string; mentions: string[];
}): Promise<void> {
  const title = p.communityName;
  const body = `${p.senderName}: ${p.preview}`;
  const data = { type: 'COMMUNITY_CHAT', communityId: p.communityId, messageId: p.messageId };

  // @mentions first: they bypass the room's mute (but honour the user's notification preferences).
  const mentioned = new Set<string>();
  await runLimited(p.mentions, PUSH_CONCURRENCY, async (userId) => {
    const created = await notificationsService.create(
      userId, 'COMMUNITY_CHAT_MENTION', `${p.senderName} mentioned you in ${p.communityName}`, p.communityId,
      undefined, { actorName: p.senderName, communityName: p.communityName },
    );
    if (!created) return; // the user muted mention notifications
    mentioned.add(userId);
    if (!isUserOnline(userId)) {
      await sendPushToUser(userId, { title, body: `${p.senderName} mentioned you: ${p.preview}`, data: { ...data, mention: '1' } });
    }
  });

  const rows = await db('community_members as cm')
    .join('users as u', 'u.id', 'cm.user_id')
    .leftJoin('community_chat_members as s', function joinSettings() {
      this.on('s.community_id', 'cm.community_id').andOn('s.user_id', 'cm.user_id');
    })
    .where('cm.community_id', p.communityId)
    .whereNot('cm.user_id', p.senderId)
    .where({ 'u.is_active': true, 'u.is_blocked': false })
    .whereRaw('COALESCE(s.muted, false) = false')
    .whereNull('s.chat_banned_at')
    // Only members that can actually receive a push: keeps big communities cheap.
    .whereExists(db('device_tokens as d').whereRaw('d.user_id = cm.user_id').select(db.raw('1')))
    .limit(MAX_PUSH_RECIPIENTS)
    .select('cm.user_id', 'u.muted_notification_types') as Array<{ user_id: string; muted_notification_types: string[] | null }>;

  const targets = rows.filter((r) =>
    !mentioned.has(r.user_id) && !isUserOnline(r.user_id) && !r.muted_notification_types?.includes('CHAT_MESSAGE'));
  await runLimited(targets, PUSH_CONCURRENCY, (r) => sendPushToUser(r.user_id, { title, body, data }));
}

// ------------------------------------------------------------------
// Edit / delete
// ------------------------------------------------------------------

async function loadMessage(communityId: string, messageId: string): Promise<Row> {
  const row = await db('community_chat_messages').where({ id: messageId, community_id: communityId }).first() as Row | undefined;
  if (!row || row['deleted_at']) throw new AppError(404, 'Message not found', 'CHAT_MESSAGE_NOT_FOUND');
  return row;
}

export async function editMessage(actor: Actor, communityId: string, messageId: string, text: string, mentionIds: string[]) {
  await assertCanChat(communityId, actor);
  const existing = await loadMessage(communityId, messageId);
  // Same answer for "someone else's" as for "missing" so ids can't be probed.
  if (existing['sender_id'] !== actor.id) throw new AppError(404, 'Message not found', 'CHAT_MESSAGE_NOT_FOUND');
  const mentions = await validateMentions(communityId, actor.id, mentionIds);
  const [row] = await db('community_chat_messages').where({ id: messageId })
    .update({ body: text, mentions: db.raw('?::uuid[]', [`{${mentions.join(',')}}`]), edited_at: db.fn.now() })
    .returning('*') as Row[];
  const [message] = await mapMessages([row], actor.id);
  emitToRoom(chatRoom(communityId), 'cchat:updated', message);
  return message;
}

export async function deleteMessage(actor: Actor, communityId: string, messageId: string) {
  const { isModerator } = await assertCanChat(communityId, actor);
  const existing = await loadMessage(communityId, messageId);
  const own = existing['sender_id'] === actor.id;
  if (!own && !isModerator) throw new AppError(404, 'Message not found', 'CHAT_MESSAGE_NOT_FOUND');
  const [row] = await db('community_chat_messages').where({ id: messageId }).update({
    body: '',
    deleted_at: db.fn.now(),
    deleted_by_id: actor.id,
    mentions: db.raw("'{}'::uuid[]"),
    // Drop the attachment/reel references too, so nothing about a deleted message survives in the row.
    attachment_url: null,
    attachment_type: null,
    attachment_name: null,
    attachment_size: null,
    attachment_mime: null,
    attachment_thumb: null,
    shared_reel_id: null,
  }).returning('*') as Row[];
  deleteChatFile(existing['attachment_url']);
  await removeChatPhotoIfUnused(existing['attachment_url']);
  const [message] = await mapMessages([row], actor.id);
  emitToRoom(chatRoom(communityId), 'cchat:updated', message);
  if (!own) void logAudit(actor.id, 'COMMUNITY_CHAT_MESSAGE_REMOVED', { communityId }, 'community_chat_messages', messageId);
  return message;
}

// ------------------------------------------------------------------
// Read state, mute, settings, moderation
// ------------------------------------------------------------------

/**
 * Moves a member's read cursor forward to a message (never backwards). The timestamp is copied inside SQL from the
 * message row: a JS Date only has millisecond precision and would land just before `created_at`.
 */
async function touchReadCursor(communityId: string, userId: string, messageId: string): Promise<boolean> {
  const res = await db.raw(
    `INSERT INTO community_chat_members (community_id, user_id, last_read_at, last_read_message_id, updated_at)
          SELECT m.community_id, ?, m.created_at, m.id, now()
            FROM community_chat_messages m WHERE m.id = ? AND m.community_id = ?
     ON CONFLICT (community_id, user_id) DO UPDATE
        SET last_read_at = EXCLUDED.last_read_at, last_read_message_id = EXCLUDED.last_read_message_id, updated_at = now()
      WHERE community_chat_members.last_read_at IS NULL OR community_chat_members.last_read_at < EXCLUDED.last_read_at`,
    [userId, messageId, communityId],
  ) as { rowCount: number };
  return res.rowCount > 0;
}

/** Marks everything up to now as read; tells the room only when it changes someone's "seen by" count. */
export async function markRead(actor: Actor, communityId: string) {
  await assertCanChat(communityId, actor);
  const latest = await db('community_chat_messages').where({ community_id: communityId }).whereNull('deleted_at')
    .orderBy([{ column: 'created_at', order: 'desc' }, { column: 'id', order: 'desc' }]).first('id', 'created_at') as
    { id: string; created_at: Date } | undefined;
  if (!latest) return { message: 'Marked as read' };
  const before = await db('community_chat_members').where({ community_id: communityId, user_id: actor.id }).first('last_read_at') as
    { last_read_at: Date | null } | undefined;
  const previous = before?.last_read_at ?? null;
  // The upsert only moves the cursor forward; no row touched = nothing new to announce.
  if (!(await touchReadCursor(communityId, actor.id, latest.id))) return { message: 'Marked as read' };
  const payload = {
    communityId,
    readerId: actor.id,
    readAt: new Date(latest.created_at).toISOString(),
    previousReadAt: previous ? new Date(previous).toISOString() : null,
  };
  emitToRoom(chatRoom(communityId), 'cchat:read', payload);
  return { message: 'Marked as read' };
}

/** Who has seen a message (its sender or a moderator may ask). */
export async function seenBy(actor: Actor, communityId: string, messageId: string, limit: number) {
  const { isModerator } = await assertCanChat(communityId, actor);
  const message = await loadMessage(communityId, messageId);
  if (message['sender_id'] !== actor.id && !isModerator) throw new AppError(404, 'Message not found', 'CHAT_MESSAGE_NOT_FOUND');
  const rows = await db('community_chat_members as s')
    .join('users as u', 'u.id', 's.user_id')
    .where('s.community_id', communityId)
    .whereNot('s.user_id', message['sender_id'] as string)
    .whereNull('s.chat_banned_at')
    .whereRaw('s.last_read_at >= ?', [message['created_at'] as Date])
    .orderBy('s.last_read_at', 'asc')
    .limit(limit)
    .select('u.id', 'u.display_name', 'u.user_name', 'u.avatar', 's.last_read_at') as Row[];
  return rows.map((r) => ({
    id: r['id'],
    displayName: (r['display_name'] as string | null) ?? (r['user_name'] as string | null) ?? null,
    avatar: (r['avatar'] as string | null) ?? null,
    seenAt: r['last_read_at'],
  }));
}

export async function setMuted(actor: Actor, communityId: string, muted: boolean) {
  await assertCanChat(communityId, actor, { ignoreDisabled: true });
  await db('community_chat_members')
    .insert({ community_id: communityId, user_id: actor.id, muted })
    .onConflict(['community_id', 'user_id'])
    .merge({ muted, updated_at: db.fn.now() });
  return { muted };
}

export async function setChatEnabled(actor: Actor, communityId: string, chatEnabled: boolean) {
  const { isModerator } = await assertCanChat(communityId, actor, { ignoreDisabled: true });
  if (!isModerator) throw new AppError(403, 'Only the community owner or an admin can change this', 'FORBIDDEN');
  await db('communities').where({ id: communityId }).update({ chat_enabled: chatEnabled });
  void logAudit(actor.id, 'COMMUNITY_CHAT_TOGGLED', { chatEnabled }, 'communities', communityId);
  if (!chatEnabled) {
    // Close the room for everyone; clients drop it on this event.
    emitToRoom(chatRoom(communityId), 'cchat:closed', { communityId });
    evictRoom(communityId);
  }
  return { chatEnabled };
}

/** Takes every socket out of a community's chat room (chat switched off). */
function evictRoom(communityId: string): void {
  void db('community_members').where({ community_id: communityId }).pluck('user_id')
    .then((ids: string[]) => ids.forEach((id) => evictFromRoom(id, chatRoom(communityId))))
    .catch(() => undefined);
}

export async function banMember(actor: Actor, communityId: string, targetId: string) {
  const { isModerator, community } = await assertCanChat(communityId, actor);
  if (!isModerator) throw new AppError(403, 'Only the community owner or an admin can do this', 'FORBIDDEN');
  if (targetId === actor.id) throw new AppError(400, 'You cannot remove yourself from the chat', 'CHAT_SELF');
  const target = await db('users').where({ id: targetId }).first('role') as { role: string } | undefined;
  if (!target) throw new AppError(404, 'Member not found', 'USER_NOT_FOUND');
  // Owners and platform admins can't be silenced by someone with less authority.
  if (isAdminRole(target.role) || community['created_by_id'] === targetId) {
    throw new AppError(403, 'This member cannot be removed from the chat', 'FORBIDDEN');
  }
  const member = await db('community_members').where({ community_id: communityId, user_id: targetId }).first('id');
  if (!member) throw new AppError(404, 'Member not found', 'USER_NOT_FOUND');
  await db('community_chat_members')
    .insert({ community_id: communityId, user_id: targetId, chat_banned_at: db.fn.now(), chat_banned_by: actor.id })
    .onConflict(['community_id', 'user_id'])
    .merge({ chat_banned_at: db.fn.now(), chat_banned_by: actor.id, updated_at: db.fn.now() });
  evictFromRoom(targetId, chatRoom(communityId));
  emitToUser(targetId, 'cchat:banned', { communityId });
  void logAudit(actor.id, 'COMMUNITY_CHAT_MEMBER_BANNED', { communityId, targetId }, 'communities', communityId);
  return { message: 'Member removed from the chat' };
}

export async function unbanMember(actor: Actor, communityId: string, targetId: string) {
  const { isModerator } = await assertCanChat(communityId, actor);
  if (!isModerator) throw new AppError(403, 'Only the community owner or an admin can do this', 'FORBIDDEN');
  await db('community_chat_members').where({ community_id: communityId, user_id: targetId })
    .update({ chat_banned_at: null, chat_banned_by: null, updated_at: db.fn.now() });
  void logAudit(actor.id, 'COMMUNITY_CHAT_MEMBER_UNBANNED', { communityId, targetId }, 'communities', communityId);
  return { message: 'Member can use the chat again' };
}

// ------------------------------------------------------------------
// Mentions, typing, attachments
// ------------------------------------------------------------------

export async function mentionable(actor: Actor, communityId: string, q: string, limit: number) {
  await assertCanChat(communityId, actor);
  const qb = db('community_members as cm')
    .join('users as u', 'u.id', 'cm.user_id')
    .leftJoin('community_chat_members as s', function joinSettings() {
      this.on('s.community_id', 'cm.community_id').andOn('s.user_id', 'cm.user_id');
    })
    .where('cm.community_id', communityId)
    .whereNot('cm.user_id', actor.id)
    .where({ 'u.is_active': true, 'u.is_blocked': false })
    .whereNull('s.chat_banned_at')
    .orderBy('u.display_name')
    .limit(limit)
    .select('u.id', 'u.display_name', 'u.user_name', 'u.avatar');
  if (q) {
    const term = `${q.replace(/[\\%_]/g, (c) => `\\${c}`)}%`;
    qb.where((b) => b.whereILike('u.display_name', term).orWhereILike('u.user_name', term));
  }
  const rows = await qb as Row[];
  return rows.map((r) => ({
    id: r['id'],
    displayName: (r['display_name'] as string | null) ?? (r['user_name'] as string | null) ?? null,
    userName: r['user_name'],
    avatar: (r['avatar'] as string | null) ?? null,
  }));
}

/** Membership is re-checked on each typing hint; failures are ignored by the gateway. */
export async function typingName(actor: Actor, communityId: string): Promise<string> {
  await assertCanChat(communityId, actor);
  const u = await db('users').where({ id: actor.id }).first('display_name', 'user_name') as
    { display_name: string | null; user_name: string } | undefined;
  return u?.display_name ?? u?.user_name ?? '';
}

/** A fresh tokenised link for an attachment (the 6 h token in the message may have expired). Members only. */
export async function refreshAttachmentUrl(actor: Actor, messageId: string): Promise<{ url: string }> {
  const row = await db('community_chat_messages').where({ id: messageId }).first() as Row | undefined;
  const notFound = new AppError(404, 'Attachment not found', 'CHAT_ATTACHMENT_INVALID');
  if (!row || row['deleted_at'] || !row['attachment_url']) throw notFound;
  await assertCanChat(row['community_id'] as string, actor).catch(() => { throw notFound; });
  const url = String(row['attachment_url']);
  return { url: url.startsWith(CHAT_PRIVATE_PREFIX) ? chatAttachmentUrl(messageId) : url };
}
