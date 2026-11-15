import { Server as SocketIOServer, Namespace } from 'socket.io';
import { z } from 'zod';
import { verifySocketToken } from '../../services/notifications.gateway';
import { SendMessageDto, ConversationIdDto } from './chat.dto';
import * as chatService from './chat.service';

let chatNs: Namespace | null = null;

const room = (userId: string): string => `user:${userId}`;

export function emitToUser(userId: string, event: string, payload: unknown): void {
  chatNs?.to(room(userId)).emit(event, payload);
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

type Ack = (res: { ok: boolean; data?: unknown; error?: string; code?: string }) => void;

// Runs a handler and reports the outcome through the client's ack callback;
// every handler re-validates input and re-checks participation in the service.
async function respond(ack: Ack | undefined, fn: () => Promise<unknown>): Promise<void> {
  try {
    const data = await fn();
    ack?.({ ok: true, data });
  } catch (err) {
    const e = err as { message?: string; code?: string };
    ack?.({ ok: false, error: e.message ?? 'Error', code: e.code });
  }
}

export function initChatGateway(io: SocketIOServer): void {
  chatNs = io.of('/chat');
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

    socket.on('chat:send', (payload: unknown, ack?: Ack) => {
      void respond(ack, async () => {
        const p = z.object({ conversationId: ConversationIdDto }).merge(SendMessageDto).parse(payload);
        return chatService.sendMessage(userId, p.conversationId, p.text, p.attachment, p.reelId);
      });
    });

    socket.on('chat:read', (payload: unknown, ack?: Ack) => {
      void respond(ack, async () => {
        const p = z.object({ conversationId: ConversationIdDto }).parse(payload);
        return chatService.markRead(userId, p.conversationId);
      });
    });

    socket.on('chat:typing', (payload: unknown) => {
      void (async () => {
        try {
          const p = z.object({ conversationId: ConversationIdDto, typing: z.boolean() }).parse(payload);
          const conv = await chatService.assertParticipant(userId, p.conversationId);
          const other = (conv['user_a_id'] === userId ? conv['user_b_id'] : conv['user_a_id']) as string;
          emitToUser(other, 'chat:typing', { conversationId: p.conversationId, userId, typing: p.typing });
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
