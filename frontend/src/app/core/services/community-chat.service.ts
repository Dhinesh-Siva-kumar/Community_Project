import { Injectable, inject } from '@angular/core';
import { Observable, Subject } from 'rxjs';
import type { Socket } from 'socket.io-client';
import { ApiService } from './api.service';
import { AuthService } from './auth.service';
import { ChatService, ChatUploadEvent } from './chat.service';
import {
  CommunityChatMentionable, CommunityChatMessage, CommunityChatSeen, CommunityChatState,
} from '../models';

interface Ack<T> { ok: boolean; data?: T; error?: string; code?: string }

export interface CommunityChatSend {
  text: string;
  attachment?: { url: string; name?: string; type: 'image' | 'video' | 'file' };
  reelId?: string;
  replyToId?: string;
  mentionIds?: string[];
}

/**
 * Community group chat. REST (`/community-chat`) for history and as the fallback, and the shared `/chat` Socket.IO
 * connection (owned by ChatService) for live events. A room (`cchat:<communityId>`) is joined only after the server
 * checks membership, and re-joined on every reconnect.
 */
@Injectable({ providedIn: 'root' })
export class CommunityChatService {
  private api = inject(ApiService);
  private auth = inject(AuthService);
  private chat = inject(ChatService);

  private joined = new Set<string>();

  message$ = new Subject<CommunityChatMessage>();
  updated$ = new Subject<CommunityChatMessage>();
  /** A member read up to `readAt` (their previous cursor was `previousReadAt`). */
  read$ = new Subject<{ communityId: string; readerId: string; readAt: string; previousReadAt: string | null }>();
  typing$ = new Subject<{ communityId: string; userId: string; displayName: string; typing: boolean }>();
  /** The owner switched chat off, or this user was removed from it. */
  closed$ = new Subject<{ communityId: string; reason: 'closed' | 'banned' }>();
  /** The shared socket reconnected and the room was re-joined: the open room should resync what it missed. */
  reconnected$ = new Subject<string>();

  constructor() {
    this.chat.bindSocket((socket) => this.attach(socket));
    // Signing out drops the socket; forget the rooms so a different account starts clean.
    this.auth.authStateChanges$.subscribe((user) => { if (!user) this.joined.clear(); });
  }

  private attach(socket: Socket): void {
    socket.on('connect', () => {
      // A new connection has no rooms: join again, then tell the open rooms to resync.
      for (const id of [...this.joined]) this.emitJoin(socket, id).then((ok) => { if (ok) this.reconnected$.next(id); });
    });
    socket.on('cchat:message', (m: CommunityChatMessage) => this.message$.next(m));
    socket.on('cchat:updated', (m: CommunityChatMessage) => this.updated$.next(m));
    socket.on('cchat:read', (e: { communityId: string; readerId: string; readAt: string; previousReadAt: string | null }) => this.read$.next(e));
    socket.on('cchat:typing', (e: { communityId: string; userId: string; displayName: string; typing: boolean }) => this.typing$.next(e));
    socket.on('cchat:closed', (e: { communityId: string }) => { this.joined.delete(e.communityId); this.closed$.next({ ...e, reason: 'closed' }); });
    socket.on('cchat:banned', (e: { communityId: string }) => { this.joined.delete(e.communityId); this.closed$.next({ ...e, reason: 'banned' }); });
  }

  private emitJoin(socket: Socket, communityId: string): Promise<boolean> {
    return new Promise((resolve) => {
      socket.timeout(8000).emit('cchat:join', { communityId }, (err: Error | null, res: Ack<unknown>) => {
        if (err || !res?.ok) { this.joined.delete(communityId); resolve(false); } else resolve(true);
      });
    });
  }

  // ── Rooms ──
  /** Joins the live room (idempotent). Resolves false when the server refuses (not a member, chat off, banned). */
  async join(communityId: string): Promise<boolean> {
    this.joined.add(communityId);
    const socket = this.chat.liveSocket;
    if (!socket?.connected) return true; // joined on connect
    return this.emitJoin(socket, communityId);
  }

  leave(communityId: string): void {
    this.joined.delete(communityId);
    this.chat.liveSocket?.emit('cchat:leave', { communityId });
  }

  // ── REST ──
  getState(communityId: string): Observable<CommunityChatState> {
    return this.api.get<CommunityChatState>(`/community-chat/communities/${communityId}/state`);
  }

  listMessages(communityId: string, opts: { beforeId?: string; afterId?: string; limit?: number } = {}): Observable<CommunityChatMessage[]> {
    return this.api.get<CommunityChatMessage[]>(`/community-chat/communities/${communityId}/messages`, {
      beforeId: opts.beforeId, afterId: opts.afterId, limit: opts.limit ?? 30,
    });
  }

  /** Sends over the socket, falling back to REST; every attempt shares a `clientId` so a retry never posts twice. */
  send(communityId: string, input: CommunityChatSend): Promise<CommunityChatMessage> {
    const clientId = typeof crypto !== 'undefined' && 'randomUUID' in crypto ? crypto.randomUUID() : `c-${Date.now()}-${Math.random().toString(36).slice(2)}`;
    const body = { ...input, mentionIds: input.mentionIds ?? [], clientId };
    const viaRest = (): Promise<CommunityChatMessage> => new Promise((resolve, reject) =>
      this.api.post<CommunityChatMessage>(`/community-chat/communities/${communityId}/messages`, body).subscribe({ next: resolve, error: reject }));
    const socket = this.chat.liveSocket;
    if (!socket?.connected) return viaRest();
    return new Promise((resolve, reject) => {
      socket.timeout(10_000).emit('cchat:send', { communityId, ...body }, (err: Error | null, res: Ack<CommunityChatMessage>) => {
        if (err) { viaRest().then(resolve, reject); return; }
        if (!res?.ok || !res.data) reject(Object.assign(new Error(res?.error ?? 'send failed'), { code: res?.code }));
        else resolve(res.data);
      });
    });
  }

  editMessage(communityId: string, messageId: string, text: string, mentionIds: string[]): Observable<CommunityChatMessage> {
    return this.api.patch<CommunityChatMessage>(`/community-chat/communities/${communityId}/messages/${messageId}`, { text, mentionIds });
  }

  deleteMessage(communityId: string, messageId: string): Observable<CommunityChatMessage> {
    return this.api.delete<CommunityChatMessage>(`/community-chat/communities/${communityId}/messages/${messageId}`);
  }

  markRead(communityId: string): void {
    const socket = this.chat.liveSocket;
    if (socket?.connected) socket.emit('cchat:read', { communityId });
    else this.api.post(`/community-chat/communities/${communityId}/read`).subscribe({ error: () => {} });
  }

  setTyping(communityId: string, typing: boolean): void {
    const socket = this.chat.liveSocket;
    if (socket?.connected) socket.emit('cchat:typing', { communityId, typing });
  }

  seenBy(communityId: string, messageId: string): Observable<CommunityChatSeen[]> {
    return this.api.get<CommunityChatSeen[]>(`/community-chat/communities/${communityId}/messages/${messageId}/seen`);
  }

  mentionable(communityId: string, q: string): Observable<CommunityChatMentionable[]> {
    return this.api.get<CommunityChatMentionable[]>(`/community-chat/communities/${communityId}/mentionable`, { q, limit: 8 });
  }

  setMuted(communityId: string, muted: boolean): Observable<{ muted: boolean }> {
    return this.api.put<{ muted: boolean }>(`/community-chat/communities/${communityId}/mute`, { muted });
  }

  setChatEnabled(communityId: string, chatEnabled: boolean): Observable<{ chatEnabled: boolean }> {
    return this.api.put<{ chatEnabled: boolean }>(`/community-chat/communities/${communityId}/settings`, { chatEnabled });
  }

  banMember(communityId: string, userId: string): Observable<unknown> {
    return this.api.post(`/community-chat/communities/${communityId}/members/${userId}/chat-ban`);
  }

  unbanMember(communityId: string, userId: string): Observable<unknown> {
    return this.api.delete(`/community-chat/communities/${communityId}/members/${userId}/chat-ban`);
  }

  // ── Attachments (same private storage and signed links as 1:1 chat) ──
  uploadAttachment(file: File): Observable<{ path: string; originalname: string }> {
    return this.chat.uploadAttachment(file);
  }

  uploadChatFile(file: File): Observable<ChatUploadEvent> {
    return this.chat.uploadChatFile(file);
  }

  refreshAttachment(messageId: string): Observable<{ url: string }> {
    return this.api.get<{ url: string }>(`/community-chat/messages/${messageId}/attachment`);
  }
}
