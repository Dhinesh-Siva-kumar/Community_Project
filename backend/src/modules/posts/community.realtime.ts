import type { Namespace } from 'socket.io';

// Emit-side of the `/community` namespace. Kept free of service imports so
// posts.service.ts / communities.service.ts can emit without a circular import
// (the gateway itself imports posts.service for join authorisation).
// Rooms live in memory: running several API instances needs the Socket.IO Redis adapter.

let communityNs: Namespace | null = null;

export function setCommunityNamespace(ns: Namespace): void {
  communityNs = ns;
}

export const communityRoom = (id: string): string => `community:${id}`;
export const postRoom = (id: string): string => `post:${id}`;
export const userRoom = (id: string): string => `user:${id}`;
export const ADMINS_ROOM = 'admins';

// A failed emit must never fail the HTTP request that already committed its DB write.
function safeEmit(room: string, event: string, payload: unknown): void {
  try {
    communityNs?.to(room).emit(event, payload);
  } catch (err) {
    console.error('[Community] emit failed:', event, err);
  }
}

export const emitToCommunity = (communityId: string, event: string, payload: unknown): void =>
  safeEmit(communityRoom(communityId), event, payload);
export const emitToPost = (postId: string, event: string, payload: unknown): void =>
  safeEmit(postRoom(postId), event, payload);
export const emitToAdmins = (event: string, payload: unknown): void =>
  safeEmit(ADMINS_ROOM, event, payload);
export const emitToCommunityUser = (userId: string, event: string, payload: unknown): void =>
  safeEmit(userRoom(userId), event, payload);

/** Closes a user's community sockets (blocked/deleted accounts). */
export function disconnectCommunityUser(userId: string): void {
  communityNs?.in(userRoom(userId)).disconnectSockets(true);
}

/** Removes a user's sockets from a community's feed room (they left it). */
export function evictFromCommunity(userId: string, communityId: string): void {
  communityNs?.in(userRoom(userId)).socketsLeave(communityRoom(communityId));
}
