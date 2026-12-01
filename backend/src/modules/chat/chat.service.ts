import db from '../../config/db';
import { AppError } from '../../middleware/errorHandler';
import { truncateText } from '../../common/text';
import { logAudit } from '../../services/audit.service';
import { sendPushToUser } from '../../services/push.service';
import { emitToUser, isUserOnline, getOnlineUserIds } from './chat.gateway';
import { assertOwnsUploads, recordUpload } from '../../services/upload-ownership.service';
import { deleteUploadedFile } from '../../services/upload-storage.service';
import {
  CHAT_PRIVATE_PREFIX,
  chatAttachmentUrl,
  chatFileFromRef,
  chatFileInfo,
  copyChatFile,
  deleteChatFile,
  takeVideoThumbnail,
} from '../../services/chat-storage.service';
import { blockMember, unblockMember } from '../users/users.service';
import { isChatModel } from '../student-connect/student-connect.service';
import { assertShareableInChat, countChatShare, sharedReelCards, type SharedReelCard } from '../reels/reels.service';
import type {
  ListMessagesQueryDtoType,
  ListConversationsQueryDtoType,
  SendMessageDtoType,
  RegisterDeviceDtoType,
} from './chat.dto';

type Row = Record<string, unknown>;

function mapMessage(row: Row, reels?: Map<string, SharedReelCard>) {
  const reelId = row['deleted_at'] ? null : (row['shared_reel_id'] as string | null) ?? null;
  return {
    id: row['id'],
    conversationId: row['conversation_id'],
    senderId: row['sender_id'],
    text: row['deleted_at'] ? '' : row['body'],
    createdAt: row['created_at'],
    attachment: row['attachment_url'] && !row['deleted_at']
      ? {
        // Videos/documents are private: the client gets a short-lived tokenised stream URL, never the stored ref.
        url: String(row['attachment_url']).startsWith(CHAT_PRIVATE_PREFIX)
          ? chatAttachmentUrl(row['id'] as string)
          : row['attachment_url'],
        type: row['attachment_type'] ?? 'image',
        name: row['attachment_name'] ?? null,
        size: row['attachment_size'] != null ? Number(row['attachment_size']) : null,
        mime: row['attachment_mime'] ?? null,
        // Preview frame of a video (inline data URI, so it never expires).
        thumbnail: row['attachment_thumb'] ?? null,
      }
      : null,
    sharedReel: reelId ? (reels?.get(reelId) ?? { id: reelId, available: false }) : null,
    editedAt: row['edited_at'] ?? null,
    deletedAt: row['deleted_at'] ?? null,
    deliveredAt: row['delivered_at'] ?? null,
    readAt: row['read_at'] ?? null,
    clientId: row['client_message_id'] ?? null,
    forwardedFrom: row['forwarded_from_id'] ? { id: row['forwarded_from_id'] } : null,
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

/** Which of `otherIds` have a block with `userId` in either direction (one pair of queries for the whole list). */
async function blockedAmong(userId: string, otherIds: string[]): Promise<Set<string>> {
  if (otherIds.length === 0) return new Set();
  const [student, user] = await Promise.all([
    db('student_blocks')
      .where((q) => q.where('blocker_user_id', userId).whereIn('blocked_user_id', otherIds)
        .orWhere((q2) => q2.where('blocked_user_id', userId).whereIn('blocker_user_id', otherIds)))
      .select('blocker_user_id', 'blocked_user_id') as Promise<Array<{ blocker_user_id: string; blocked_user_id: string }>>,
    db('user_blocks')
      .where((q) => q.where('blocker_id', userId).whereIn('blocked_id', otherIds)
        .orWhere((q2) => q2.where('blocked_id', userId).whereIn('blocker_id', otherIds)))
      .select('blocker_id', 'blocked_id') as Promise<Array<{ blocker_id: string; blocked_id: string }>>,
  ]);
  const out = new Set<string>();
  for (const r of student) out.add(r.blocker_user_id === userId ? r.blocked_user_id : r.blocker_user_id);
  for (const r of user) out.add(r.blocker_id === userId ? r.blocked_id : r.blocker_id);
  return out;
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
function chatDisabled(who: 'sender' | 'recipient'): AppError {
  return new AppError(
    403,
    who === 'recipient' ? 'This member is not accepting messages' : 'Turn on "Allow chats" in Settings to send messages',
    'CHAT_DISABLED',
  );
}

export async function getOrCreateConversation(userId: string, otherUserId: string, contextType: string) {
  if (userId === otherUserId) throw new AppError(400, 'Cannot chat with yourself', 'CHAT_SELF');

  const other = await db('users').where({ id: otherUserId }).select('is_blocked', 'is_active', 'chat_allowed').first() as
    { is_blocked: boolean; is_active: boolean; chat_allowed: boolean } | undefined;
  if (!other || other.is_blocked || !other.is_active) throw new AppError(404, 'User not found', 'USER_NOT_FOUND');
  if (await eitherBlocked(userId, otherUserId)) {
    throw new AppError(403, 'You cannot message this user', 'CHAT_BLOCKED');
  }
  if (other.chat_allowed === false) throw chatDisabled('recipient');
  const me = await db('users').where({ id: userId }).select('chat_allowed').first() as { chat_allowed: boolean } | undefined;
  if (me?.chat_allowed === false) throw chatDisabled('sender');

  const [a, b] = sortedPair(userId, otherUserId);
  let conv = await db('chat_conversations').where({ user_a_id: a, user_b_id: b }).first() as Row | undefined;
  if (!conv) {
    const { contextId } = await canStartConversation(userId, otherUserId, contextType);
    // Member-to-member chats need the recipient's consent; feature-gated ones (student connect) are pre-approved.
    const isRequest = contextType === 'direct';
    [conv] = await db('chat_conversations')
      .insert({
        user_a_id: a,
        user_b_id: b,
        context_type: contextType,
        context_id: contextId,
        status: isRequest ? 'PENDING' : 'ACCEPTED',
        requested_by: isRequest ? userId : null,
      })
      .onConflict(['user_a_id', 'user_b_id'])
      .ignore()
      .returning('*') as Row[];
    // Lost a creation race: the other request already inserted it.
    conv ??= await db('chat_conversations').where({ user_a_id: a, user_b_id: b }).first() as Row;
  } else if (conv['status'] === 'DECLINED' && conv['requested_by'] !== userId) {
    // The member who declined now reaches out themselves: that re-opens the chat both ways.
    [conv] = await db('chat_conversations').where({ id: conv['id'] })
      .update({ status: 'ACCEPTED', responded_at: db.fn.now() }).returning('*') as Row[];
    emitRequestUpdated(conv);
  }
  return summarise(conv, userId);
}

/**
 * Builds the list rows for many conversations with two queries total (partners + unread counts),
 * instead of two queries per conversation.
 */
async function summariseMany(convs: Row[], userId: string) {
  if (convs.length === 0) return [];
  const otherIds = convs.map((c) => otherParticipant(c, userId));
  const convIds = convs.map((c) => c['id'] as string);
  const [others, unread, blocked, settings] = await Promise.all([
    // The viewer's own row rides along (for their show_presence flag) — it never matches an `otherId` lookup below.
    db('users').whereIn('id', [...otherIds, userId])
      .select('id', 'display_name', 'user_name', 'avatar', 'last_active_at', 'chat_allowed', 'show_presence') as Promise<Row[]>,
    db('chat_messages')
      .whereIn('conversation_id', convIds)
      .whereNull('read_at')
      .whereNull('deleted_at')
      .whereNot('sender_id', userId)
      .groupBy('conversation_id')
      .select('conversation_id')
      .count({ total: '*' }) as unknown as Promise<Array<{ conversation_id: string; total: string | number }>>,
    blockedAmong(userId, otherIds),
    db('chat_conversation_settings').where({ user_id: userId }).whereIn('conversation_id', convIds)
      .select('conversation_id', 'muted') as Promise<Array<{ conversation_id: string; muted: boolean }>>,
  ]);
  const mutedBy = new Set(settings.filter((s) => s.muted).map((s) => s.conversation_id));
  const byId = new Map(others.map((o) => [o['id'] as string, o]));
  const unreadBy = new Map(unread.map((u) => [u.conversation_id, Number(u.total)]));
  const online = getOnlineUserIds();
  // Reciprocal (WhatsApp-style): hiding your own status also hides everyone else's from you.
  const viewerShowsPresence = (byId.get(userId)?.['show_presence'] as boolean | undefined) !== false;

  return convs.map((conv) => {
    const otherId = otherParticipant(conv, userId);
    const other = byId.get(otherId);
    const otherShowsPresence = (other?.['show_presence'] as boolean | undefined) !== false;
    const presenceAllowed = viewerShowsPresence && otherShowsPresence;
    return {
      id: conv['id'],
      contextType: conv['context_type'] ?? null,
      otherUser: {
        id: otherId,
        displayName: (other?.['display_name'] as string | null) ?? (other?.['user_name'] as string | null) ?? null,
        avatar: (other?.['avatar'] as string | null) ?? null,
        chatAllowed: other?.['chat_allowed'] !== false,
        // Blocked partners (either direction) never see presence; hidden presence is mutual.
        online: !blocked.has(otherId) && presenceAllowed && online.has(otherId),
        lastActiveAt: (blocked.has(otherId) || !presenceAllowed) ? null : ((other?.['last_active_at'] as string | null) ?? null),
      },
      lastMessagePreview: conv['last_message_preview'] ?? null,
      lastMessageAt: conv['last_message_at'] ?? null,
      requestStatus: (conv['status'] as string | undefined) ?? 'ACCEPTED',
      requestedByMe: conv['requested_by'] === userId,
      unreadCount: unreadBy.get(conv['id'] as string) ?? 0,
      muted: mutedBy.has(conv['id'] as string),
    };
  });
}

async function summarise(conv: Row, userId: string) {
  return (await summariseMany([conv], userId))[0];
}

/** One page of the inbox, newest first. Pass the last row's `lastMessageAt` as `before` for the next page. */
export async function listConversations(userId: string, query: ListConversationsQueryDtoType) {
  const qb = db('chat_conversations')
    .where((b) => b.where('user_a_id', userId).orWhere('user_b_id', userId))
    .whereNotNull('last_message_at')
    .where((b) => {
      if (query.box === 'requests') {
        b.where('status', 'PENDING').whereNot('requested_by', userId);
      } else {
        // Accepted chats, plus requests I sent (so I can see "waiting for them"); never ones I received or declined.
        b.where('status', 'ACCEPTED').orWhere((s) => s.where('status', 'PENDING').where('requested_by', userId));
      }
    })
    // "Deleted for me" conversations come back when a newer message arrives.
    .whereNotExists(db('chat_conversation_settings as s')
      .whereRaw('s.conversation_id = chat_conversations.id AND s.user_id = ? AND s.hidden_at IS NOT NULL AND s.hidden_at >= chat_conversations.last_message_at', [userId])
      .select(db.raw('1')))
    .orderBy('last_message_at', 'desc')
    .limit(query.limit);
  if (query.before) qb.andWhere('last_message_at', '<', query.before);
  return summariseMany(await qb as Row[], userId);
}

export async function getConversation(userId: string, conversationId: string) {
  return summarise(await assertParticipant(userId, conversationId), userId);
}

export async function getUnreadCount(userId: string) {
  const [row] = await db('chat_messages as m')
    .join('chat_conversations as c', 'm.conversation_id', 'c.id')
    .where((b) => b.where('c.user_a_id', userId).orWhere('c.user_b_id', userId))
    .whereNull('m.read_at')
    .whereNull('m.deleted_at')
    .whereNot('m.sender_id', userId)
    .whereNotExists(db('user_blocks as b').whereRaw('b.blocker_id = ? AND b.blocked_id = m.sender_id', [userId]).select(db.raw('1')))
    // Requests I haven't accepted (or declined ones) never light the unread badge; they have their own count.
    .where((q) => q.where('c.status', 'ACCEPTED').orWhere('c.requested_by', userId))
    .count({ total: '*' }) as Array<{ total: string | number }>;

  const [req] = await db('chat_conversations as c')
    .where((b) => b.where('c.user_a_id', userId).orWhere('c.user_b_id', userId))
    .where('c.status', 'PENDING')
    .whereNot('c.requested_by', userId)
    .whereNotNull('c.last_message_at')
    .whereNotExists(db('user_blocks as b').whereRaw('b.blocker_id = ? AND b.blocked_id = c.requested_by', [userId]).select(db.raw('1')))
    .count({ total: '*' }) as Array<{ total: string | number }>;
  return { count: Number(row?.total ?? 0), requestCount: Number(req?.total ?? 0) };
}

// ------------------------------------------------------------------
// Messages
// ------------------------------------------------------------------
export async function listMessages(userId: string, conversationId: string, query: ListMessagesQueryDtoType) {
  await assertParticipant(userId, conversationId);
  // Cursors compare (created_at, id) against the cursor message, so rows sharing a timestamp are neither
  // repeated nor skipped (a JS Date also loses Postgres' microseconds, which `before` can't avoid).
  const cursor = (op: '<' | '>', id: string) =>
    db.raw(
      `(created_at, id) ${op} (SELECT created_at, id FROM chat_messages WHERE id = ? AND conversation_id = ?)`,
      [id, conversationId],
    );

  if (query.afterId) {
    const rows = await db('chat_messages')
      .where({ conversation_id: conversationId })
      .whereRaw(cursor('>', query.afterId))
      .orderBy([{ column: 'created_at', order: 'asc' }, { column: 'id', order: 'asc' }])
      .limit(query.limit) as Row[];
    return mapMessages(rows);
  }

  const qb = db('chat_messages')
    .where({ conversation_id: conversationId })
    .orderBy([{ column: 'created_at', order: 'desc' }, { column: 'id', order: 'desc' }])
    .limit(query.limit);
  if (query.beforeId) qb.whereRaw(cursor('<', query.beforeId));
  else if (query.before) qb.andWhere('created_at', '<', query.before);
  const rows = await qb as Row[];
  return mapMessages(rows.reverse());
}

/** Maps messages, filling in the cards of any shared reels in one query. */
async function mapMessages(rows: Row[]) {
  const reelIds = rows.map((r) => r['shared_reel_id'] as string | null).filter((id): id is string => !!id);
  const reels = reelIds.length ? await sharedReelCards(reelIds) : undefined;
  return rows.map((r) => mapMessage(r, reels));
}

export function attachmentPreview(type?: string, name?: string): string {
  if (type === 'video') return '🎥 Video';
  if (type === 'file') return `📄 ${truncateText(name ?? 'Document', 60)}`;
  return '📷 Photo';
}

/**
 * Validates a private video/document reference: it must be a stored chat file this user uploaded,
 * not already attached to another message, and its real type must match what the client claims.
 * Size and MIME come from the server's own copy of the file.
 */
export async function assertPrivateAttachment(
  userId: string,
  ref: string,
  type: 'video' | 'file',
): Promise<{ size: number; mime: string; thumb: string | null }> {
  const file = chatFileFromRef(ref);
  const info = file ? await chatFileInfo(file) : null;
  if (!file || !info || info.kind !== type) {
    throw new AppError(400, 'Attachment not found', 'CHAT_ATTACHMENT_INVALID');
  }
  const owned = await db('upload_ownership').where({ path: ref, user_id: userId }).first();
  if (!owned) throw new AppError(400, 'One or more files were not uploaded by you', 'UPLOAD_NOT_OWNED');
  // One file, one message: deleting a message removes its file, so it must not be shared.
  const used = await db('chat_messages').where({ attachment_url: ref }).first('id')
    ?? await db('community_chat_messages').where({ attachment_url: ref }).first('id');
  if (used) throw new AppError(409, 'Attachment already sent', 'CHAT_ATTACHMENT_USED');
  return { size: info.size, mime: info.mime, thumb: type === 'video' ? await takeVideoThumbnail(file) : null };
}

/** An open socket outlives the handshake check, so re-verify both accounts on every send. */
async function assertActiveAndUnblocked(userId: string, recipientId: string): Promise<void> {
  const accounts = await db('users').whereIn('id', [userId, recipientId]).select('id', 'is_blocked', 'is_active', 'chat_allowed') as
    Array<{ id: string; is_blocked: boolean; is_active: boolean; chat_allowed: boolean }>;
  const sender = accounts.find((u) => u.id === userId);
  if (!sender || sender.is_blocked || !sender.is_active) {
    throw new AppError(403, 'Your account cannot send messages', 'CHAT_SENDER_INACTIVE');
  }
  const recipient = accounts.find((u) => u.id === recipientId);
  if (!recipient || recipient.is_blocked || !recipient.is_active) {
    throw new AppError(404, 'User not found', 'USER_NOT_FOUND');
  }
  if (await eitherBlocked(userId, recipientId)) {
    throw new AppError(403, 'You cannot message this user', 'CHAT_BLOCKED');
  }
  if (recipient.chat_allowed === false) throw chatDisabled('recipient');
  if (sender.chat_allowed === false) throw chatDisabled('sender');
}

interface RequestState {
  status: string;
  iAmRequester: boolean;
  acceptsByReplying: boolean;
  reopens: boolean;
}

/** Message-request rules. The requester gets one plain text message until the recipient accepts or replies. */
async function resolveRequestState(
  userId: string,
  conversationId: string,
  conv: Row,
  hasAttachmentOrReel: boolean,
): Promise<RequestState> {
  const status = (conv['status'] as string | undefined) ?? 'ACCEPTED';
  const iAmRequester = conv['requested_by'] === userId;
  const acceptsByReplying = status === 'PENDING' && !iAmRequester;
  if (status === 'DECLINED' && iAmRequester) {
    throw new AppError(403, 'This member is not accepting messages from you', 'CHAT_REQUEST_DECLINED');
  }
  if (status === 'PENDING' && iAmRequester) {
    if (hasAttachmentOrReel) {
      throw new AppError(409, 'Attachments and reels can be sent once your message request is accepted', 'CHAT_REQUEST_PENDING');
    }
    const [sent] = await db('chat_messages')
      .where({ conversation_id: conversationId, sender_id: userId }).whereNull('deleted_at')
      .count({ total: '*' }) as Array<{ total: string | number }>;
    if (Number(sent?.total ?? 0) >= 1) {
      throw new AppError(409, 'Wait for them to accept your message request', 'CHAT_REQUEST_PENDING');
    }
  }
  // A DECLINED conversation can only be written to by the decliner, which re-opens it.
  const reopens = status === 'DECLINED' && !iAmRequester;
  return { status, iAmRequester, acceptsByReplying, reopens };
}

/** The actual insert + inbox pointer + realtime/push side effects, shared by a normal send and a forward. */
async function insertAndEmit(
  userId: string,
  conversationId: string,
  conv: Row,
  text: string,
  attachment: SendMessageDtoType['attachment'] | undefined,
  attachmentMeta: { size: number | null; mime: string | null; thumb: string | null },
  reelId: string | undefined,
  clientId: string | undefined,
  recipientId: string,
  reqState: RequestState,
  forwardedFromId?: string,
): Promise<Row> {
  const { status, iAmRequester, acceptsByReplying, reopens } = reqState;
  const fallbackPreview = reelId ? '🎬 Reel' : attachmentPreview(attachment?.type, attachment?.name);
  const online = isUserOnline(recipientId);
  const preview = text ? truncateText(text, 200) : fallbackPreview;
  let row: Row;
  try {
    row = await db.transaction(async (trx) => {
      const [inserted] = await trx('chat_messages')
        .insert({
          conversation_id: conversationId,
          sender_id: userId,
          body: text,
          attachment_url: attachment?.url ?? null,
          attachment_type: attachment ? attachment.type : null,
          attachment_name: attachment?.name ?? null,
          attachment_size: attachmentMeta.size,
          attachment_mime: attachmentMeta.mime,
          attachment_thumb: attachmentMeta.thumb,
          shared_reel_id: reelId ?? null,
          client_message_id: clientId ?? null,
          forwarded_from_id: forwardedFromId ?? null,
          delivered_at: online ? db.fn.now() : null,
        })
        .returning('*') as Row[];
      // Only move the inbox pointer forward, using the DB's own timestamps, so two concurrent sends
      // can't leave last_message_at / the preview pointing at the older message.
      await trx.raw(
        `UPDATE chat_conversations c
            SET last_message_at = m.created_at, last_message_preview = ?
           FROM chat_messages m
          WHERE m.id = ? AND c.id = m.conversation_id
            AND (c.last_message_at IS NULL OR c.last_message_at <= m.created_at)`,
        [preview, inserted['id'] as string],
      );
      // Replying to a request (or writing to someone you declined) accepts the chat.
      if (acceptsByReplying || reopens) {
        await trx('chat_conversations').where({ id: conversationId })
          .update({ status: 'ACCEPTED', responded_at: trx.fn.now() });
      }
      return inserted;
    });
  } catch (err) {
    // Lost a race with a concurrent retry of the same clientId: return what the winner stored.
    if (clientId && (err as { code?: string }).code === '23505') {
      const existing = await db('chat_messages')
        .where({ conversation_id: conversationId, sender_id: userId, client_message_id: clientId })
        .first() as Row | undefined;
      if (existing) return existing;
    }
    throw err;
  }

  // Counted only now that the message exists (a failed send must not inflate the reel's shares).
  if (reelId) countChatShare(reelId).catch(() => undefined);

  const [message] = await mapMessages([row]);
  // Recipient gets the message; the sender's other devices stay in sync.
  emitToUser(recipientId, 'chat:message', message);
  emitToUser(userId, 'chat:message', message);
  if (acceptsByReplying || reopens) {
    emitRequestUpdated({ ...conv, status: 'ACCEPTED' });
  } else if (status === 'PENDING' && iAmRequester) {
    emitToUser(recipientId, 'chat:request', { conversationId });
  }

  // A request never shows its text in a push: the recipient hasn't agreed to hear from the sender yet.
  const isIncomingRequest = status === 'PENDING' && iAmRequester;
  if (!online) {
    pushIncoming(userId, recipientId, conversationId, isIncomingRequest ? 'sent you a message request' : (text || fallbackPreview))
      .catch(() => undefined);
  }
  return row;
}

export async function sendMessage(
  userId: string,
  conversationId: string,
  text: string,
  attachment?: SendMessageDtoType['attachment'],
  reelId?: string,
  clientId?: string,
) {
  if (!text && !attachment && !reelId) throw new AppError(400, 'Message is empty', 'CHAT_EMPTY_MESSAGE');
  const conv = await assertParticipant(userId, conversationId);
  // A retried send (ack timeout, REST fallback) returns the stored message instead of posting twice.
  if (clientId) {
    const existing = await db('chat_messages')
      .where({ conversation_id: conversationId, sender_id: userId, client_message_id: clientId })
      .first() as Row | undefined;
    if (existing) return (await mapMessages([existing]))[0];
  }
  // Admins are never chat participants' uploaders of record here: ownership always applies.
  let attachmentMeta: { size: number | null; mime: string | null; thumb: string | null } = { size: null, mime: null, thumb: null };
  if (attachment?.type === 'image') {
    await assertOwnsUploads(userId, false, attachment.url);
  } else if (attachment) {
    attachmentMeta = await assertPrivateAttachment(userId, attachment.url, attachment.type);
  }
  const recipientId = otherParticipant(conv, userId);
  await assertActiveAndUnblocked(userId, recipientId);
  // Only published public reels the sender can see; sending one counts as a share.
  if (reelId) await assertShareableInChat(reelId, userId);
  const reqState = await resolveRequestState(userId, conversationId, conv, !!attachment || !!reelId);

  const row = await insertAndEmit(userId, conversationId, conv, text, attachment, attachmentMeta, reelId, clientId, recipientId, reqState);
  void logAudit(userId, 'CHAT_MESSAGE_SENT', {}, 'chat_messages', row['id'] as string);
  return (await mapMessages([row]))[0];
}

// ------------------------------------------------------------------
// Forward
// ------------------------------------------------------------------

// Mirrors chatMessageLimiter's per-user cap (60/min): a forward fans out to several targets in one
// request, so the HTTP middleware (which only counts the request itself) can't weight it by target
// count. In-process only — same single-instance trade-off as presence/the socket limiters above.
const FORWARD_LIMIT = 60;
const FORWARD_WINDOW_MS = 60_000;
const forwardCounters = new Map<string, { count: number; windowStart: number }>();

function consumeForwardBudget(userId: string, weight: number): void {
  const now = Date.now();
  const entry = forwardCounters.get(userId);
  if (!entry || now - entry.windowStart >= FORWARD_WINDOW_MS) {
    forwardCounters.set(userId, { count: weight, windowStart: now });
  } else if (entry.count + weight > FORWARD_LIMIT) {
    throw new AppError(429, 'Too many messages, please slow down.', 'RATE_LIMITED');
  } else {
    entry.count += weight;
  }
}

/** Copies a video/document attachment to a brand-new private file owned by the forwarder. */
async function copyPrivateChatFile(ref: string, forwarderId: string): Promise<{ ref: string; size: number; mime: string }> {
  const copy = await copyChatFile(ref);
  if (!copy) throw new AppError(404, 'Attachment not found', 'CHAT_ATTACHMENT_INVALID');
  await recordUpload(copy.ref, forwarderId);
  return copy;
}

export interface ForwardResult {
  conversationId: string;
  status: 'sent' | 'error';
  message?: ReturnType<typeof mapMessage>;
  error?: { code: string; message: string };
}

async function forwardToOne(userId: string, original: Row, targetConversationId: string, clientId: string | undefined): Promise<ForwardResult> {
  try {
    const conv = await assertParticipant(userId, targetConversationId);
    // A retried forward (same clientId) returns what's already stored for this target instead of duplicating.
    if (clientId) {
      const existing = await db('chat_messages')
        .where({ conversation_id: targetConversationId, sender_id: userId, client_message_id: clientId })
        .first() as Row | undefined;
      if (existing) return { conversationId: targetConversationId, status: 'sent', message: (await mapMessages([existing]))[0] };
    }

    const reelId = (original['shared_reel_id'] as string | null) ?? undefined;
    const originalType = original['attachment_type'] as string | null;
    let text = '';
    let attachment: SendMessageDtoType['attachment'] | undefined;
    let attachmentMeta: { size: number | null; mime: string | null; thumb: string | null } = { size: null, mime: null, thumb: null };

    if (reelId) {
      // text stays '' — the card is rebuilt from the reel id on read, same as a normal share.
    } else if (originalType === 'image' && original['attachment_url']) {
      // Photos are public and reused by reference: no new file, no new ownership row (the path is a
      // primary key with a single owner already) — the forwarder just points a new message at it.
      attachment = {
        type: 'image',
        url: original['attachment_url'] as string,
        ...(original['attachment_name'] ? { name: original['attachment_name'] as string } : {}),
      };
      attachmentMeta = {
        size: original['attachment_size'] != null ? Number(original['attachment_size']) : null,
        mime: (original['attachment_mime'] as string | null) ?? null,
        thumb: null,
      };
    } else if ((originalType === 'video' || originalType === 'file') && original['attachment_url']) {
      // Private files are one-per-message: copy the bytes to a fresh file the forwarder owns.
      const copy = await copyPrivateChatFile(original['attachment_url'] as string, userId);
      attachment = {
        type: originalType as 'video' | 'file',
        url: copy.ref,
        ...(original['attachment_name'] ? { name: original['attachment_name'] as string } : {}),
      };
      // The preview frame is already a data URI on the original row — copy that value, not a file.
      attachmentMeta = { size: copy.size, mime: copy.mime, thumb: (original['attachment_thumb'] as string | null) ?? null };
    } else {
      text = (original['body'] as string | null) ?? '';
    }

    const recipientId = otherParticipant(conv, userId);
    await assertActiveAndUnblocked(userId, recipientId);
    // Re-validated fresh for every target: a reel can go private/be removed between forwards.
    if (reelId) await assertShareableInChat(reelId, userId);
    const reqState = await resolveRequestState(userId, targetConversationId, conv, !!attachment || !!reelId);

    const row = await insertAndEmit(
      userId, targetConversationId, conv, text, attachment, attachmentMeta, reelId, clientId, recipientId, reqState,
      original['id'] as string,
    );
    void logAudit(userId, 'CHAT_MESSAGE_FORWARDED', {
      originalMessageId: original['id'],
      sourceConversationId: original['conversation_id'],
      targetConversationId,
      newMessageId: row['id'],
    }, 'chat_messages', row['id'] as string);
    return { conversationId: targetConversationId, status: 'sent', message: (await mapMessages([row]))[0] };
  } catch (err) {
    if (err instanceof AppError) {
      return { conversationId: targetConversationId, status: 'error', error: { code: err.code ?? 'CHAT_FORWARD_FAILED', message: err.message } };
    }
    console.error('[Chat] forward to one target failed:', err);
    return { conversationId: targetConversationId, status: 'error', error: { code: 'INTERNAL_ERROR', message: 'Something went wrong' } };
  }
}

/**
 * Forwards one message into up to 5 conversations. Each target is independently validated and
 * reported: one blocked/pending/rate-limited target does not stop the others from going through.
 */
export async function forwardMessage(
  userId: string,
  messageId: string,
  conversationIds: string[],
  clientId?: string,
): Promise<{ results: ForwardResult[] }> {
  const original = await db('chat_messages').where({ id: messageId }).first() as Row | undefined;
  if (!original || original['deleted_at']) throw new AppError(404, 'Message not found', 'CHAT_MESSAGE_NOT_FOUND');
  await assertParticipant(userId, original['conversation_id'] as string);

  const targets = [...new Set(conversationIds)];
  consumeForwardBudget(userId, targets.length);

  const results: ForwardResult[] = [];
  for (const targetId of targets) {
    results.push(await forwardToOne(userId, original, targetId, clientId));
  }
  return { results };
}

/** Tells everyone who has a conversation with `userId` that they came online / went offline. */
export async function broadcastPresence(userId: string, online: boolean): Promise<void> {
  const rows = await db('chat_conversations')
    .where((b) => b.where('user_a_id', userId).orWhere('user_b_id', userId))
    .select('user_a_id', 'user_b_id') as Array<{ user_a_id: string; user_b_id: string }>;
  const partners = rows.map((r) => (r.user_a_id === userId ? r.user_b_id : r.user_a_id));
  if (partners.length === 0) return;
  const [blocked, presenceRows] = await Promise.all([
    blockedAmong(userId, partners),
    db('users').whereIn('id', [...partners, userId]).select('id', 'show_presence') as
      Promise<Array<{ id: string; show_presence: boolean }>>,
  ]);
  const showsPresence = new Map(presenceRows.map((r) => [r.id, r.show_presence !== false]));
  // Hiding my own status: nobody is told, regardless of their own setting.
  if (showsPresence.get(userId) === false) return;
  const payload = { userId, online, lastActiveAt: online ? null : new Date().toISOString() };
  for (const p of partners) {
    // Reciprocal: a partner who has hidden their own status doesn't see mine either.
    if (!blocked.has(p) && showsPresence.get(p) !== false) emitToUser(p, 'chat:presence', payload);
  }
}

/** Relays a typing hint to the other participant unless the pair is blocked. Throws for non-participants. */
export async function relayTyping(userId: string, conversationId: string, typing: boolean): Promise<void> {
  const conv = await assertParticipant(userId, conversationId);
  const other = otherParticipant(conv, userId);
  if (await eitherBlocked(userId, other)) return;
  emitToUser(other, 'chat:typing', { conversationId, userId, typing });
}

/** Keeps the inbox preview in step when the conversation's latest message changes (one atomic statement). */
async function refreshLastPreview(conversationId: string, messageId: string, preview: string): Promise<void> {
  await db.raw(
    `UPDATE chat_conversations SET last_message_preview = ?
      WHERE id = ?
        AND (SELECT id FROM chat_messages WHERE conversation_id = ? ORDER BY created_at DESC, id DESC LIMIT 1) = ?`,
    [preview, conversationId, conversationId, messageId],
  );
}

async function loadOwnMessage(userId: string, conversationId: string, messageId: string) {
  const conv = await assertParticipant(userId, conversationId);
  const row = await db('chat_messages').where({ id: messageId, conversation_id: conversationId }).first() as Row | undefined;
  // Same answer for "missing" and "someone else's" so ids can't be probed.
  if (!row || row['sender_id'] !== userId || row['deleted_at']) {
    throw new AppError(404, 'Message not found', 'CHAT_MESSAGE_NOT_FOUND');
  }
  return { conv, row };
}

function broadcastUpdate(conv: Row, userId: string, message: ReturnType<typeof mapMessage>): void {
  emitToUser(otherParticipant(conv, userId), 'chat:updated', message);
  emitToUser(userId, 'chat:updated', message);
}

export async function editMessage(userId: string, conversationId: string, messageId: string, text: string) {
  const { conv } = await loadOwnMessage(userId, conversationId, messageId);
  // Editing is a way of messaging the other person, so a block applies (deleting your own message stays allowed).
  if (await eitherBlocked(userId, otherParticipant(conv, userId))) {
    throw new AppError(403, 'You cannot message this user', 'CHAT_BLOCKED');
  }
  const [row] = await db('chat_messages')
    .where({ id: messageId })
    .update({ body: text, edited_at: db.fn.now() })
    .returning('*') as Row[];
  await refreshLastPreview(conversationId, messageId, truncateText(text, 200));
  const [message] = await mapMessages([row]);
  broadcastUpdate(conv, userId, message);
  void logAudit(userId, 'CHAT_MESSAGE_EDITED', {}, 'chat_messages', messageId);
  return message;
}

/** Deletes a chat photo (and its ownership row) once no message references it any more. */
export async function removeChatPhotoIfUnused(ref: unknown): Promise<void> {
  if (typeof ref !== 'string' || !ref.startsWith('/uploads/chat/')) return;
  const stillUsed = await db('chat_messages').where({ attachment_url: ref }).first('id')
    ?? await db('community_chat_messages').where({ attachment_url: ref }).first('id');
  if (stillUsed) return;
  deleteUploadedFile(ref);
  await db('upload_ownership').where({ path: ref }).del();
}

export async function deleteMessage(userId: string, conversationId: string, messageId: string) {
  const { conv, row: existing } = await loadOwnMessage(userId, conversationId, messageId);
  const [row] = await db('chat_messages')
    .where({ id: messageId })
    // Drop the attachment/reel references too, so nothing about a deleted message survives in the row.
    .update({
      body: '',
      deleted_at: db.fn.now(),
      attachment_url: null,
      attachment_type: null,
      attachment_name: null,
      attachment_size: null,
      attachment_mime: null,
      attachment_thumb: null,
      shared_reel_id: null,
    })
    .returning('*') as Row[];
  // Private videos/documents are removed from disk with the message (photos keep today's behaviour).
  deleteChatFile(existing['attachment_url']);
  await removeChatPhotoIfUnused(existing['attachment_url']);
  await refreshLastPreview(conversationId, messageId, 'Message deleted');
  const message = mapMessage(row);
  broadcastUpdate(conv, userId, message);
  void logAudit(userId, 'CHAT_MESSAGE_DELETED', {}, 'chat_messages', messageId);
  return message;
}

async function pushIncoming(senderId: string, recipientId: string, conversationId: string, text: string): Promise<void> {
  const recipient = await db('users').where({ id: recipientId }).select('muted_notification_types').first() as
    { muted_notification_types: string[] | null } | undefined;
  if (recipient?.muted_notification_types?.includes('CHAT_MESSAGE')) return;
  const convSettings = await db('chat_conversation_settings')
    .where({ conversation_id: conversationId, user_id: recipientId }).first('muted') as { muted: boolean } | undefined;
  if (convSettings?.muted) return;

  const sender = await db('users').where({ id: senderId }).select('display_name', 'user_name').first() as
    { display_name: string | null; user_name: string } | undefined;
  await sendPushToUser(recipientId, {
    title: sender?.display_name ?? sender?.user_name ?? 'New message',
    body: truncateText(text, 120, '...'),
    data: { type: 'CHAT_MESSAGE', conversationId, senderId },
  });
}

// ------------------------------------------------------------------
// Message requests
// ------------------------------------------------------------------
function emitRequestUpdated(conv: Row): void {
  const payload = { conversationId: conv['id'], status: conv['status'] };
  emitToUser(conv['user_a_id'] as string, 'chat:request-updated', payload);
  emitToUser(conv['user_b_id'] as string, 'chat:request-updated', payload);
}

/** Only the recipient (not the requester) may answer a PENDING request. */
async function loadAnswerableRequest(userId: string, conversationId: string): Promise<Row> {
  const conv = await assertParticipant(userId, conversationId);
  if (conv['status'] !== 'PENDING' || conv['requested_by'] === userId) {
    throw new AppError(409, 'There is no message request to answer', 'CHAT_NO_REQUEST');
  }
  return conv;
}

export async function acceptRequest(userId: string, conversationId: string) {
  await loadAnswerableRequest(userId, conversationId);
  const [conv] = await db('chat_conversations').where({ id: conversationId })
    .update({ status: 'ACCEPTED', responded_at: db.fn.now() }).returning('*') as Row[];
  emitRequestUpdated(conv);
  void logAudit(userId, 'CHAT_REQUEST_ACCEPTED', {}, 'chat_conversations', conversationId);
  return summarise(conv, userId);
}

export async function declineRequest(userId: string, conversationId: string) {
  await loadAnswerableRequest(userId, conversationId);
  const [conv] = await db('chat_conversations').where({ id: conversationId })
    .update({ status: 'DECLINED', responded_at: db.fn.now() }).returning('*') as Row[];
  await markRead(userId, conversationId); // a declined request must not keep a badge alive
  emitRequestUpdated(conv);
  void logAudit(userId, 'CHAT_REQUEST_DECLINED', {}, 'chat_conversations', conversationId);
  return { message: 'Request declined' };
}

/** Block the other member from inside a thread (also declines a pending request and hides the thread). */
export async function blockFromChat(userId: string, conversationId: string) {
  const conv = await assertParticipant(userId, conversationId);
  const otherId = otherParticipant(conv, userId);
  const result = await blockMember(userId, otherId);
  if (conv['status'] === 'PENDING' && conv['requested_by'] !== userId) {
    const [updated] = await db('chat_conversations').where({ id: conversationId })
      .update({ status: 'DECLINED', responded_at: db.fn.now() }).returning('*') as Row[];
    emitRequestUpdated(updated);
  }
  await hideConversation(userId, conversationId);
  return result;
}

export async function unblockFromChat(userId: string, conversationId: string) {
  const conv = await assertParticipant(userId, conversationId);
  return unblockMember(userId, otherParticipant(conv, userId));
}

/** Silences push for one conversation (this user only). Messages still arrive and count as unread. */
export async function setMuted(userId: string, conversationId: string, muted: boolean) {
  await assertParticipant(userId, conversationId);
  await db('chat_conversation_settings')
    .insert({ conversation_id: conversationId, user_id: userId, muted })
    .onConflict(['conversation_id', 'user_id'])
    .merge({ muted, updated_at: db.fn.now() });
  return { muted };
}

/** "Delete for me": hides the conversation from this user's inbox until a newer message arrives. Nothing is deleted. */
export async function hideConversation(userId: string, conversationId: string) {
  await assertParticipant(userId, conversationId);
  await db('chat_conversation_settings')
    .insert({ conversation_id: conversationId, user_id: userId, hidden_at: db.fn.now() })
    .onConflict(['conversation_id', 'user_id'])
    .merge({ hidden_at: db.fn.now(), updated_at: db.fn.now() });
  await markRead(userId, conversationId); // a hidden conversation must not keep a badge alive
  return { message: 'Conversation hidden' };
}

export async function markRead(userId: string, conversationId: string) {
  const conv = await assertParticipant(userId, conversationId);
  // DB clock (like created_at) so a message can never appear read before it was created.
  const updated = await db('chat_messages')
    .where({ conversation_id: conversationId, read_at: null })
    .whereNot('sender_id', userId)
    .update({ read_at: db.fn.now(), delivered_at: db.raw('COALESCE(delivered_at, now())') })
    .returning(['id', 'read_at']) as Array<{ id: string; read_at: Date | string }>;

  if (updated.length > 0) {
    const readAt = new Date(updated[0].read_at).toISOString();
    emitToUser(otherParticipant(conv, userId), 'chat:read', { conversationId, readerId: userId, readAt });
    // The reader's other devices clear their unread badge too.
    emitToUser(userId, 'chat:read', { conversationId, readerId: userId, readAt });
  }
  return { message: 'Marked as read', updated: updated.length };
}

/** On socket connect: anything sent while the user was offline is now delivered. */
export async function markDeliveredForUser(userId: string): Promise<void> {
  // Knex ignores .join() on UPDATE for Postgres, so scope by conversation with a subquery.
  const rows = await db('chat_messages')
    .whereIn('conversation_id', db('chat_conversations')
      .select('id')
      .where((b) => b.where('user_a_id', userId).orWhere('user_b_id', userId)))
    .whereNull('delivered_at')
    .whereNot('sender_id', userId)
    .update({ delivered_at: db.fn.now() })
    .returning(['conversation_id', 'sender_id', 'delivered_at']) as unknown as
      Array<{ conversation_id: string; sender_id: string; delivered_at: Date | string }>;

  const seen = new Set<string>();
  for (const r of rows) {
    const key = `${r.sender_id}:${r.conversation_id}`;
    if (seen.has(key)) continue;
    seen.add(key);
    emitToUser(r.sender_id, 'chat:delivered', {
      conversationId: r.conversation_id,
      deliveredAt: new Date(r.delivered_at).toISOString(),
    });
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

// ------------------------------------------------------------------
// Private attachments (videos / documents)
// ------------------------------------------------------------------

/** Resolves the stored file behind a message's private attachment, or null (missing, deleted, not private). */
export async function getAttachmentFile(messageId: string) {
  // Message ids are uuids, so the same signed link also serves community group chat attachments.
  const row = (await db('chat_messages').where({ id: messageId }).first()
    ?? await db('community_chat_messages').where({ id: messageId }).first()) as Row | undefined;
  if (!row || row['deleted_at']) return null;
  const file = chatFileFromRef(row['attachment_url']);
  if (!file) return null;
  return {
    file,
    name: (row['attachment_name'] as string | null) ?? file,
    mime: (row['attachment_mime'] as string | null) ?? 'application/octet-stream',
    kind: row['attachment_type'] as string,
  };
}

/** A fresh tokenised link for a message's video/document (or the photo path), for participants only. */
export async function refreshAttachmentUrl(userId: string, messageId: string): Promise<{ url: string }> {
  const row = await db('chat_messages').where({ id: messageId }).first() as Row | undefined;
  if (!row || row['deleted_at'] || !row['attachment_url']) {
    throw new AppError(404, 'Attachment not found', 'CHAT_ATTACHMENT_INVALID');
  }
  // Same answer for "missing" and "not yours" so ids can't be probed.
  await assertParticipant(userId, row['conversation_id'] as string).catch(() => {
    throw new AppError(404, 'Attachment not found', 'CHAT_ATTACHMENT_INVALID');
  });
  const url = String(row['attachment_url']);
  return { url: url.startsWith(CHAT_PRIVATE_PREFIX) ? chatAttachmentUrl(messageId) : url };
}
