import { Injectable, inject } from '@angular/core';
import { Subject } from 'rxjs';
import { io, Socket } from 'socket.io-client';
import { AuthService } from './auth.service';
import { ApiService } from './api.service';
import { Post, Comment } from '../models';
import { environment } from '../../../environments/environment';

/**
 * Live community updates over the backend's `/community` Socket.IO namespace
 * (same JWT handshake as chat). The service owns the socket and the set of rooms
 * the UI asked for, and re-joins them after every reconnect; components subscribe
 * to the Subjects and patch their own state. REST stays the source of truth:
 * `reconnected$` tells open screens to reload what they may have missed.
 */
@Injectable({ providedIn: 'root' })
export class CommunityRealtimeService {
  private auth = inject(AuthService);
  private api = inject(ApiService);

  private socket: Socket | null = null;
  private hasConnectedBefore = false;
  private lastAuthProbe = 0;
  private communities = new Set<string>();
  private posts = new Set<string>();

  /** An approved post appeared in a joined community. */
  postCreated$ = new Subject<{ post: Post }>();
  postUpdated$ = new Subject<{ post: Post }>();
  /** A post left the public feed (deleted, rejected, or sent back for moderation). */
  postRemoved$ = new Subject<{ id: string; communityId: string }>();
  postLikes$ = new Subject<{ postId: string; likeCount: number; actorId: string }>();
  postComments$ = new Subject<{ postId: string; commentCount: number }>();
  commentCreated$ = new Subject<{ comment: Comment; commentCount: number; actorId: string }>();
  commentDeleted$ = new Subject<{ commentId: string; postId: string; commentCount: number }>();
  /** Admins only: a post entered the approval queue. */
  postPending$ = new Subject<{ post: Post }>();
  /** The author's (and admins') view of a post changing status: APPROVED, REJECTED, NEEDS_INFO, PENDING or DELETED. */
  postStatus$ = new Subject<{ id: string; status: string }>();
  /** Reconnected after a drop (not the first connect): reload anything that may have changed meanwhile. */
  reconnected$ = new Subject<void>();

  constructor() {
    this.auth.authStateChanges$.subscribe((user) => {
      if (user) this.connect();
      else this.disconnect();
    });
  }

  joinCommunity(id: string): void { this.communities.add(id); this.emitJoin('community:join', id); }
  leaveCommunity(id: string): void { this.communities.delete(id); this.socket?.emit('community:leave', { id }); }
  joinPost(id: string): void { this.posts.add(id); this.emitJoin('post:join', id); }
  leavePost(id: string): void { this.posts.delete(id); this.socket?.emit('post:leave', { id }); }

  private emitJoin(event: string, id: string): void {
    // Not connected yet: the `connect` handler joins everything in the sets.
    if (!this.socket?.connected) return;
    this.socket.emit(event, { id }, (res: { ok: boolean; code?: string }) => {
      // The server refused (hidden, left, deleted): stop trying to re-join it on reconnect.
      if (res && !res.ok && res.code !== 'RATE_LIMITED') {
        if (event === 'community:join') this.communities.delete(id);
        else this.posts.delete(id);
      }
    });
  }

  private connect(): void {
    if (this.socket) return;
    this.socket = io(`${environment.wsUrl}/community`, {
      auth: (cb) => cb({ token: this.auth.getAccessToken() }),
      transports: ['websocket', 'polling'],
    });

    this.socket.on('connect', () => {
      this.communities.forEach((id) => this.emitJoin('community:join', id));
      this.posts.forEach((id) => this.emitJoin('post:join', id));
      if (this.hasConnectedBefore) this.reconnected$.next();
      this.hasConnectedBefore = true;
    });
    // A rejected handshake usually means an expired access token; only the REST layer refreshes tokens,
    // so make one cheap authenticated call (throttled) and let the next reconnect read the new token.
    this.socket.on('connect_error', () => {
      const now = Date.now();
      if (now - this.lastAuthProbe < 30_000) return;
      this.lastAuthProbe = now;
      this.api.get('/chat/unread-count').subscribe({ error: () => {} });
    });

    this.socket.on('post:created', (e) => this.postCreated$.next(e));
    this.socket.on('post:updated', (e) => this.postUpdated$.next(e));
    this.socket.on('post:removed', (e) => this.postRemoved$.next(e));
    this.socket.on('post:likes', (e) => this.postLikes$.next(e));
    this.socket.on('post:comments', (e) => this.postComments$.next(e));
    this.socket.on('comment:created', (e) => this.commentCreated$.next(e));
    this.socket.on('comment:deleted', (e) => this.commentDeleted$.next(e));
    this.socket.on('post:pending', (e) => this.postPending$.next(e));
    this.socket.on('post:status', (e) => this.postStatus$.next(e));
  }

  private disconnect(): void {
    this.socket?.disconnect();
    this.socket = null;
    this.hasConnectedBefore = false;
  }
}
