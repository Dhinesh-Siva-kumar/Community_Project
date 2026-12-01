import { Server as SocketIOServer, Namespace } from 'socket.io';
import { z, ZodError } from 'zod';
import { env } from '../../config/env';
import { AppError } from '../../middleware/errorHandler';
import { verifySocketToken } from '../../services/notifications.gateway';
import { SendMessageDto, ConversationIdDto } from './chat.dto';
import * as chatService from './chat.service';
import { registerCommunityChatHandlers } from '../community-chat/community-chat.gateway';
import { runWithRequestContext, parseAcceptLanguage, type RequestContext } from '../../services/request-context';

let chatNs: Namespace | null = null;

const room = (userId: string): string => `user:${userId}`;

export function emitToUser(userId: string, event: string, payload: unknown): void {
  chatNs?.to(room(userId)).emit(event, payload);
}

/** Emits to a Socket.IO room of the /chat namespace (used by community group chat: `cchat:<communityId>`). */
export function emitToRoom(roomName: string, event: string, payload: unknown): void {
  try {
    chatNs?.to(roomName).emit(event, payload);
  } catch (err) {
    console.error('[Chat] room emit failed:', event, err);
  }
}

/** Removes one user's sockets from a room (they left a community / were banned from its chat). */
export function evictFromRoom(userId: string, roomName: string): void {
  chatNs?.in(room(userId)).socketsLeave(roomName);
}

// Presence lives in memory: O(1) reads instead of asking Socket.IO to enumerate sockets on every list/search call.
// (Single-process only; with several API instances this needs the Socket.IO Redis adapter plus shared presence.)
const socketCounts = new Map<string, number>();
const onlineIds = new Set<string>();

/** Users with at least one live chat socket. Read-only view; do not mutate. */
export function getOnlineUserIds(): ReadonlySet<string> {
  return onlineIds;
}

export function isUserOnline(userId: string): boolean {
  return onlineIds.has(userId);
}

export type Ack = (res: { ok: boolean; data?: unknown; error?: string; code?: string }) => void;
export type SocketLimiter = (kind: 'send' | 'read' | 'typing') => boolean;
export type Responder = (ack: Ack | undefined, fn: () => Promise<unknown>) => Promise<void>;

// Runs a handler and reports the outcome through the client's ack callback;
// every handler re-validates input and re-checks participation in the service.
async function respond(ack: Ack | undefined, fn: () => Promise<unknown>): Promise<void> {
  try {
    const data = await fn();
    ack?.({ ok: true, data });
  } catch (err) {
    // Only AppError messages are written for clients; Zod/DB errors stay generic.
    if (err instanceof AppError) {
      ack?.({ ok: false, error: err.message, code: err.code });
    } else if (err instanceof ZodError) {
      ack?.({ ok: false, error: 'Invalid request', code: 'VALIDATION_ERROR' });
    } else {
      ack?.({ ok: false, error: 'Something went wrong', code: 'INTERNAL_ERROR' });
    }
  }
}

// Socket events skip the Express rate limiters, so each connection gets its own
// fixed-window budget per event type (per process, like the HTTP limiters).
const SOCKET_LIMITS = { send: 60, read: 120, typing: 90 } as const;
function makeSocketLimiter(): (kind: keyof typeof SOCKET_LIMITS) => boolean {
  const counts: Record<string, number> = {};
  let windowStart = Date.now();
  return (kind) => {
    const now = Date.now();
    if (now - windowStart >= 60_000) {
      windowStart = now;
      for (const k of Object.keys(counts)) counts[k] = 0;
    }
    counts[kind] = (counts[kind] ?? 0) + 1;
    return counts[kind] <= SOCKET_LIMITS[kind];
  };
}

/**
 * Request context for socket events, so audit rows written while handling
 * chat:* / cchat:* (e.g. CHAT_MESSAGE_SENT) carry an IP and device like HTTP
 * ones. Mirrors Express with `trust proxy` 1: the right-most X-Forwarded-For
 * entry is the address the reverse proxy saw.
 */
function socketRequestContext(handshake: { address: string; headers: Record<string, string | string[] | undefined> }): RequestContext {
  const xff = handshake.headers['x-forwarded-for'];
  const forwarded = (Array.isArray(xff) ? xff.join(',') : xff ?? '').split(',').map((s) => s.trim()).filter(Boolean);
  const ua = handshake.headers['user-agent'];
  const lang = handshake.headers['accept-language'];
  return {
    ipAddress: forwarded.length ? forwarded[forwarded.length - 1]! : handshake.address || null,
    userAgent: (Array.isArray(ua) ? ua[0] : ua) ?? null,
    lang: parseAcceptLanguage(Array.isArray(lang) ? lang[0] : lang),
  };
}

export function initChatGateway(io: SocketIOServer): void {
  chatNs = io.of('/chat');
  // Feature flag: with chat off the namespace refuses every connection (the clients do not even try).
  chatNs.use((_socket, next) => (env.CHAT_ENABLED ? next() : next(new Error('CHAT_DISABLED'))));
  chatNs.use(verifySocketToken);

  chatNs.on('connection', (socket) => {
    const userId = socket.data['userId'] as string;
    void socket.join(room(userId));
    void chatService.markDeliveredForUser(userId).catch(() => undefined);

    // Presence: tell this user's chat partners when their first socket opens / last one closes.
    const open = (socketCounts.get(userId) ?? 0) + 1;
    socketCounts.set(userId, open);
    if (open === 1) {
      onlineIds.add(userId);
      void chatService.broadcastPresence(userId, true).catch(() => undefined);
    }
    socket.on('disconnect', () => {
      const left = (socketCounts.get(userId) ?? 1) - 1;
      if (left > 0) { socketCounts.set(userId, left); return; }
      socketCounts.delete(userId);
      onlineIds.delete(userId);
      void chatService.broadcastPresence(userId, false).catch(() => undefined);
    });

    const allow = makeSocketLimiter();

    // Every event handler on this socket runs inside the handshake's request context.
    const ctx = socketRequestContext(socket.handshake);
    socket.use((_packet, next) => runWithRequestContext(ctx, () => next()));

    // Community group chat events (cchat:*) share this connection and its rate budget.
    registerCommunityChatHandlers(socket, allow, respond);

    socket.on('chat:send', (payload: unknown, ack?: Ack) => {
      void respond(ack, async () => {
        if (!allow('send')) throw new AppError(429, 'Too many messages, please slow down.', 'RATE_LIMITED');
        const p = z.object({ conversationId: ConversationIdDto }).merge(SendMessageDto).parse(payload);
        return chatService.sendMessage(userId, p.conversationId, p.text, p.attachment, p.reelId, p.clientId);
      });
    });

    socket.on('chat:read', (payload: unknown, ack?: Ack) => {
      void respond(ack, async () => {
        if (!allow('read')) throw new AppError(429, 'Too many requests, please slow down.', 'RATE_LIMITED');
        const p = z.object({ conversationId: ConversationIdDto }).parse(payload);
        return chatService.markRead(userId, p.conversationId);
      });
    });

    socket.on('chat:typing', (payload: unknown) => {
      void (async () => {
        try {
          if (!allow('typing')) return; // best-effort hint: just drop the excess
          const p = z.object({ conversationId: ConversationIdDto, typing: z.boolean() }).parse(payload);
          await chatService.relayTyping(userId, p.conversationId, p.typing);
        } catch {
          // Typing hints are best-effort.
        }
      })();
    });
  });
}

/** Closes a user's chat sockets (blocked/deleted accounts). */
export function disconnectChatUser(userId: string): void {
  chatNs?.in(room(userId)).disconnectSockets(true);
}
