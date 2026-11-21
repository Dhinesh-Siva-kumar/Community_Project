import { Server as SocketIOServer } from 'socket.io';
import { z, ZodError } from 'zod';
import db from '../../config/db';
import { AppError } from '../../middleware/errorHandler';
import { verifySocketToken } from '../../services/notifications.gateway';
import { getUserCountry, applyNonAdminVisibilityRestriction } from '../../services/community-visibility.service';
import { isAdminRole } from '../../common/roles';
import * as postsService from './posts.service';
import {
  setCommunityNamespace, communityRoom, postRoom, userRoom, ADMINS_ROOM,
} from './community.realtime';

type Ack = (res: { ok: boolean; error?: string; code?: string }) => void;

const MAX_COMMUNITY_ROOMS = 10;
const MAX_POST_ROOMS = 30;
const JOIN_LIMIT_PER_MIN = 120;

const IdDto = z.object({ id: z.string().uuid() });

async function respond(ack: Ack | undefined, fn: () => Promise<void>): Promise<void> {
  try {
    await fn();
    ack?.({ ok: true });
  } catch (err) {
    if (err instanceof AppError) ack?.({ ok: false, error: err.message, code: err.code });
    else if (err instanceof ZodError) ack?.({ ok: false, error: 'Invalid request', code: 'VALIDATION_ERROR' });
    else ack?.({ ok: false, error: 'Something went wrong', code: 'INTERNAL_ERROR' });
  }
}

// Same visibility rule as reading a community's feed over REST.
async function assertCanViewCommunity(communityId: string, userId: string, isAdmin: boolean): Promise<void> {
  const exists = await db('communities').where({ id: communityId }).first('id');
  if (!exists) throw new AppError(404, 'Community not found', 'COMMUNITY_NOT_FOUND');
  if (isAdmin) return;
  const country = await getUserCountry(userId);
  const visible = await db('communities as c')
    .where('c.id', communityId)
    .modify((qb) => applyNonAdminVisibilityRestriction(qb, 'c.', userId, country))
    .first('c.id');
  if (!visible) throw new AppError(404, 'Community not found', 'COMMUNITY_NOT_FOUND');
}

export function initCommunityGateway(io: SocketIOServer): void {
  const ns = io.of('/community');
  setCommunityNamespace(ns);
  ns.use(verifySocketToken);

  ns.on('connection', (socket) => {
    const userId = socket.data['userId'] as string;
    const isAdmin = isAdminRole(socket.data['role'] as string | undefined);
    void socket.join(userRoom(userId));
    if (isAdmin) void socket.join(ADMINS_ROOM);

    // Socket events skip the Express limiters: one fixed 60 s budget per connection.
    let windowStart = Date.now();
    let used = 0;
    const allow = (): boolean => {
      const now = Date.now();
      if (now - windowStart >= 60_000) { windowStart = now; used = 0; }
      return ++used <= JOIN_LIMIT_PER_MIN;
    };
    const count = (prefix: string): number =>
      [...socket.rooms].filter((r) => r.startsWith(prefix)).length;

    socket.on('community:join', (payload: unknown, ack?: Ack) => {
      void respond(ack, async () => {
        if (!allow()) throw new AppError(429, 'Too many requests, please slow down.', 'RATE_LIMITED');
        const { id } = IdDto.parse(payload);
        if (!socket.rooms.has(communityRoom(id)) && count('community:') >= MAX_COMMUNITY_ROOMS) {
          throw new AppError(429, 'Too many open communities', 'TOO_MANY_ROOMS');
        }
        await assertCanViewCommunity(id, userId, isAdmin);
        await socket.join(communityRoom(id));
      });
    });

    socket.on('community:leave', (payload: unknown, ack?: Ack) => {
      void respond(ack, async () => {
        const { id } = IdDto.parse(payload);
        await socket.leave(communityRoom(id));
      });
    });

    socket.on('post:join', (payload: unknown, ack?: Ack) => {
      void respond(ack, async () => {
        if (!allow()) throw new AppError(429, 'Too many requests, please slow down.', 'RATE_LIMITED');
        const { id } = IdDto.parse(payload);
        if (!socket.rooms.has(postRoom(id)) && count('post:') >= MAX_POST_ROOMS) {
          throw new AppError(429, 'Too many open posts', 'TOO_MANY_ROOMS');
        }
        // findOne applies the moderation + community visibility gate (404 when hidden).
        await postsService.findOne(id, userId, isAdmin);
        await socket.join(postRoom(id));
      });
    });

    socket.on('post:leave', (payload: unknown, ack?: Ack) => {
      void respond(ack, async () => {
        const { id } = IdDto.parse(payload);
        await socket.leave(postRoom(id));
      });
    });
  });
}
