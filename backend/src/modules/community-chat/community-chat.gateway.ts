import type { Socket } from 'socket.io';
import { z } from 'zod';
import { AppError } from '../../middleware/errorHandler';
import type { Ack, Responder, SocketLimiter } from '../chat/chat.gateway';
import { SendCommunityMessageDto, CommunityIdDto } from './community-chat.dto';
import * as service from './community-chat.service';

// Community group chat rides on the /chat namespace and connection (same JWT handshake, same per-connection
// rate budget). Rooms are `cchat:<communityId>`; a socket may only join one after a membership check.
const MAX_CHAT_ROOMS = 10;
const TYPING_TTL_MS = 5000;

const IdPayload = z.object({ communityId: CommunityIdDto });

export function registerCommunityChatHandlers(socket: Socket, allow: SocketLimiter, respond: Responder): void {
  const actor = (): service.Actor => ({ id: socket.data['userId'] as string, role: socket.data['role'] as string | undefined });
  const roomCount = (): number => [...socket.rooms].filter((r) => r.startsWith('cchat:')).length;
  // Typing hints are throttled per room so a held key doesn't broadcast on every keystroke.
  const lastTyping = new Map<string, number>();
  let cachedName: string | null = null;

  socket.on('cchat:join', (payload: unknown, ack?: Ack) => {
    void respond(ack, async () => {
      if (!allow('read')) throw new AppError(429, 'Too many requests, please slow down.', 'RATE_LIMITED');
      const { communityId } = IdPayload.parse(payload);
      const room = service.chatRoom(communityId);
      if (!socket.rooms.has(room) && roomCount() >= MAX_CHAT_ROOMS) {
        throw new AppError(429, 'Too many open chats', 'TOO_MANY_ROOMS');
      }
      await service.assertCanChat(communityId, actor());
      await socket.join(room);
      return { joined: true };
    });
  });

  socket.on('cchat:leave', (payload: unknown, ack?: Ack) => {
    void respond(ack, async () => {
      const { communityId } = IdPayload.parse(payload);
      await socket.leave(service.chatRoom(communityId));
      lastTyping.delete(communityId);
      return { left: true };
    });
  });

  socket.on('cchat:send', (payload: unknown, ack?: Ack) => {
    void respond(ack, async () => {
      if (!allow('send')) throw new AppError(429, 'Too many messages, please slow down.', 'RATE_LIMITED');
      const p = z.object({ communityId: CommunityIdDto }).merge(SendCommunityMessageDto).parse(payload);
      const { communityId, ...input } = p;
      return service.sendMessage(actor(), communityId, input);
    });
  });

  socket.on('cchat:read', (payload: unknown, ack?: Ack) => {
    void respond(ack, async () => {
      if (!allow('read')) throw new AppError(429, 'Too many requests, please slow down.', 'RATE_LIMITED');
      const { communityId } = IdPayload.parse(payload);
      return service.markRead(actor(), communityId);
    });
  });

  socket.on('cchat:typing', (payload: unknown) => {
    void (async () => {
      try {
        if (!allow('typing')) return; // best-effort hint: just drop the excess
        const p = z.object({ communityId: CommunityIdDto, typing: z.boolean() }).parse(payload);
        const room = service.chatRoom(p.communityId);
        if (!socket.rooms.has(room)) return; // only people who joined (and passed the membership check)
        const now = Date.now();
        if (p.typing && now - (lastTyping.get(p.communityId) ?? 0) < TYPING_TTL_MS / 2) return;
        if (p.typing) lastTyping.set(p.communityId, now); else lastTyping.delete(p.communityId);
        if (cachedName === null) cachedName = await service.typingName(actor(), p.communityId);
        socket.to(room).emit('cchat:typing', {
          communityId: p.communityId,
          userId: actor().id,
          displayName: cachedName,
          typing: p.typing,
        });
      } catch {
        // Typing hints are best-effort.
      }
    })();
  });
}
