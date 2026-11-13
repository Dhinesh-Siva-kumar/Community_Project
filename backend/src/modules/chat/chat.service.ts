import db from '../../config/db';
import { AppError } from '../../middleware/errorHandler';
import { logAudit } from '../../services/audit.service';
import { sendPushToUser } from '../../services/push.service';
import { emitToUser, isUserOnline } from './chat.gateway';
import { isChatModel } from '../student-connect/student-connect.service';
import type {
  ListMessagesQueryDtoType,
  RegisterDeviceDtoType,
} from './chat.dto';

type Row = Record<string, unknown>;

function mapMessage(row: Row) {
  return {
    id: row['id'],
    conversationId: row['conversation_id'],
    senderId: row['sender_id'],
    text: row['body'],
    createdAt: row['created_at'],
    deliveredAt: row['delivered_at'] ?? null,
    readAt: row['read_at'] ?? null,
  };
}

function sortedPair(a: string, b: string): [string, string] {
  return a < b ? [a, b] : [b, a];
}

function otherParticipant(conv: Row, userId: string): string {
  return (conv['user_a_id'] === userId ? conv['user_b_id'] : conv['user_a_id']) as string;
}

// ------------------------------------------------------------------
// Authorization
// ------------------------------------------------------------------

/** Every REST and socket action goes through this: only the two participants get in. */
export async function assertParticipant(userId: string, conversationId: string): Promise<Row> {
  const conv = await db('chat_conversations').where({ id: conversationId }).first() as Row | undefined;
  // Same answer for "missing" and "not yours" so ids can't be probed.
  if (!conv || (conv['user_a_id'] !== userId && conv['user_b_id'] !== userId)) {
    throw new AppError(404, 'Conversation not found', 'CHAT_CONVERSATION_NOT_FOUND');
  }
  return conv;
}

async function eitherBlocked(a: string, b: string): Promise<boolean> {
  const [studentBlock, userBlock] = await Promise.all([
    db('student_blocks')
      .where((q) => q.where({ blocker_user_id: a, blocked_user_id: b })
        .orWhere({ blocker_user_id: b, blocked_user_id: a }))
      .first(),
    db('user_blocks')
      .where((q) => q.where({ blocker_id: a, blocked_id: b }).orWhere({ blocker_id: b, blocked_id: a }))
      .first(),
  ]);
  return !!studentBlock || !!userBlock;
}

/** Feature policy for opening a brand-new conversation. */
async function canStartConversation(a: string, b: string, contextType: string): Promise<{ contextId: string | null }> {
  if (contextType === 'direct') {
    // Any active member may message any other; the target's status and blocks
    // are already checked by getOrCreateConversation.
    return { contextId: null };
  }
  if (contextType === 'student_connect') {
    if (!isChatModel()) throw new AppError(404, 'Not found', 'NOT_FOUND');
    const [x, y] = sortedPair(a, b);
    const connection = await db('student_connections').where({ user_a_id: x, user_b_id: y }).first() as Row | undefined;
    if (!connection) throw new AppError(403, 'You can only chat with your connections', 'CHAT_NOT_CONNECTED');
    return { contextId: connection['id'] as string };
  }
  throw new AppError(400, 'Unsupported conversation context', 'CHAT_BAD_CONTEXT');
}

// ------------------------------------------------------------------
// Conversations
// ------------------------------------------------------------------
export async function getOrCreateConversation(userId: string, otherUserId: string, contextType: string) {
  if (userId === otherUserId) throw new AppError(400, 'Cannot chat with yourself', 'CHAT_SELF');

  const other = await db('users').where({ id: otherUserId }).select('is_blocked', 'is_active').first() as
    { is_blocked: boolean; is_active: boolean } | undefined;
  if (!other || other.is_blocked || !other.is_active) throw new AppError(404, 'User not found', 'USER_NOT_FOUND');
  if (await eitherBlocked(userId, otherUserId)) {
    throw new AppError(403, 'You cannot message this user', 'CHAT_BLOCKED');
  }

  const [a, b] = sortedPair(userId, otherUserId);
  let conv = await db('chat_conversations').where({ user_a_id: a, user_b_id: b }).first() as Row | undefined;
  if (!conv) {
    const { contextId } = await canStartConversation(userId, otherUserId, contextType);
    [conv] = await db('chat_conversations')
      .insert({ user_a_id: a, user_b_id: b, context_type: contextType, context_id: contextId })
      .onConflict(['user_a_id', 'user_b_id'])
      .ignore()
      .returning('*') as Row[];
    // Lost a creation race: the other request already inserted it.
    conv ??= await db('chat_conversations').where({ user_a_id: a, user_b_id: b }).first() as Row;
  }
  return summarise(conv, userId);
}

async function summarise(conv: Row, userId: string) {
  const otherId = otherParticipant(conv, userId);
  const [other, unread] = await Promise.all([
    db('users').where({ id: otherId }).select('id', 'display_name', 'user_name', 'avatar').first() as Promise<Row | undefined>,
    db('chat_messages')
      .where({ conversation_id: conv['id'], read_at: null })
      .whereNot('sender_id', userId)
      .count({ total: '*' })
      .first() as Promise<{ total: string | number } | undefined>,
  ]);
  return {
    id: conv['id'],
    contextType: conv['context_type'] ?? null,
    otherUser: {
      id: otherId,
      displayName: (other?.['display_name'] as string | null) ?? (other?.['user_name'] as string | null) ?? null,
      avatar: (other?.['avatar'] as string | null) ?? null,
    },
    lastMessagePreview: conv['last_message_preview'] ?? null,
    lastMessageAt: conv['last_message_at'] ?? null,
    unreadCount: Number(unread?.total ?? 0),
  };
}

export async function listConversations(userId: string) {
  const rows = await db('chat_conversations')
    .where((b) => b.where('user_a_id', userId).orWhere('user_b_id', userId))
    .whereNotNull('last_message_at')
    .orderBy('last_message_at', 'desc')
    .limit(200) as Row[];
  return Promise.all(rows.map((c) => summarise(c, userId)));
}

export async function getConversation(userId: string, conversationId: string) {
  return summarise(await assertParticipant(userId, conversationId), userId);
}

export async function getUnreadCount(userId: string) {
  const [row] = await db('chat_messages as m')
    .join('chat_conversations as c', 'm.conversation_id', 'c.id')
    .where((b) => b.where('c.user_a_id', userId).orWhere('c.user_b_id', userId))
    .whereNull('m.read_at')
    .whereNot('m.sender_id', userId)
    .count({ total: '*' }) as Array<{ total: string | number }>;
  return { count: Number(row?.total ?? 0) };
}

// ------------------------------------------------------------------
// Messages
// ------------------------------------------------------------------
export async function listMessages(userId: string, conversationId: string, query: ListMessagesQueryDtoType) {
  await assertParticipant(userId, conversationId);
  const qb = db('chat_messages').where({ conversation_id: conversationId }).orderBy('created_at', 'desc').limit(query.limit);
  if (query.before) qb.andWhere('created_at', '<', query.before);
  const rows = await qb as Row[];
  return rows.reverse().map(mapMessage);
}

export async function sendMessage(userId: string, conversationId: string, text: string) {
  const conv = await assertParticipant(userId, conversationId);
  const recipientId = otherParticipant(conv, userId);
  if (await eitherBlocked(userId, recipientId)) {
    throw new AppError(403, 'You cannot message this user', 'CHAT_BLOCKED');
  }

  const online = await isUserOnline(recipientId);
  const [row] = await db('chat_messages')
    .insert({
      conversation_id: conversationId,
      sender_id: userId,
      body: text,
      delivered_at: online ? db.fn.now() : null,
    })
    .returning('*') as Row[];
  await db('chat_conversations')
    .where({ id: conversationId })
    .update({ last_message_at: row['created_at'], last_message_preview: text.slice(0, 200) });

  const message = mapMessage(row);
  // Recipient gets the message; the sender's other devices stay in sync.
  emitToUser(recipientId, 'chat:message', message);
  emitToUser(userId, 'chat:message', message);

  if (!online) void pushIncoming(userId, recipientId, conversationId, text);
  void logAudit(userId, 'CHAT_MESSAGE_SENT', {}, 'chat_messages', row['id'] as string);
  return message;
}

async function pushIncoming(senderId: string, recipientId: string, conversationId: string, text: string): Promise<void> {
  const recipient = await db('users').where({ id: recipientId }).select('muted_notification_types').first() as
    { muted_notification_types: string[] | null } | undefined;
  if (recipient?.muted_notification_types?.includes('CHAT_MESSAGE')) return;

  const sender = await db('users').where({ id: senderId }).select('display_name', 'user_name').first() as
    { display_name: string | null; user_name: string } | undefined;
  await sendPushToUser(recipientId, {
    title: sender?.display_name ?? sender?.user_name ?? 'New message',
    body: text.length > 120 ? `${text.slice(0, 117)}...` : text,
    data: { type: 'CHAT_MESSAGE', conversationId, senderId },
  });
}

export async function markRead(userId: string, conversationId: string) {
  const conv = await assertParticipant(userId, conversationId);
  const readAt = new Date().toISOString();
  const updated = await db('chat_messages')
    .where({ conversation_id: conversationId, read_at: null })
    .whereNot('sender_id', userId)
    .update({ read_at: readAt, delivered_at: db.raw('COALESCE(delivered_at, ?)', [readAt]) })
    .returning('id') as Array<{ id: string }>;

  if (updated.length > 0) {
    emitToUser(otherParticipant(conv, userId), 'chat:read', { conversationId, readerId: userId, readAt });
    // The reader's other devices clear their unread badge too.
    emitToUser(userId, 'chat:read', { conversationId, readerId: userId, readAt });
  }
  return { message: 'Marked as read', updated: updated.length };
}

/** On socket connect: anything sent while the user was offline is now delivered. */
export async function markDeliveredForUser(userId: string): Promise<void> {
  const now = new Date().toISOString();
  // Knex ignores .join() on UPDATE for Postgres, so scope by conversation with a subquery.
  const rows = await db('chat_messages')
    .whereIn('conversation_id', db('chat_conversations')
      .select('id')
      .where((b) => b.where('user_a_id', userId).orWhere('user_b_id', userId)))
    .whereNull('delivered_at')
    .whereNot('sender_id', userId)
    .update({ delivered_at: now })
    .returning(['conversation_id', 'sender_id']) as unknown as Array<{ conversation_id: string; sender_id: string }>;

  const seen = new Set<string>();
  for (const r of rows) {
    const key = `${r.sender_id}:${r.conversation_id}`;
    if (seen.has(key)) continue;
    seen.add(key);
    emitToUser(r.sender_id, 'chat:delivered', { conversationId: r.conversation_id, deliveredAt: now });
  }
}

// ------------------------------------------------------------------
// Devices (push)
// ------------------------------------------------------------------
export async function registerDevice(userId: string, dto: RegisterDeviceDtoType) {
  await db('device_tokens')
    .insert({ user_id: userId, token: dto.token, platform: dto.platform })
    .onConflict('token')
    .merge({ user_id: userId, platform: dto.platform, last_seen_at: db.fn.now() });
  return { message: 'Device registered' };
}

export async function unregisterDevice(userId: string, token: string) {
  await db('device_tokens').where({ user_id: userId, token }).delete();
  return { message: 'Device unregistered' };
}
