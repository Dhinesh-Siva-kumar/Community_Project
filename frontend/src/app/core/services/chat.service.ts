import { Injectable, inject, signal } from '@angular/core';
import { HttpEventType } from '@angular/common/http';
import { Observable, Subject, filter, map, tap } from 'rxjs';
import { io, Socket } from 'socket.io-client';
import { ApiService } from './api.service';
import { AuthService } from './auth.service';
import { FeatureFlagsService } from './feature-flags.service';
import { ChatConversation, ChatMessage } from '../models';
import { environment } from '../../../environments/environment';

const CONVERSATION_PAGE = 30;

export interface ChatUploadResult { url: string; type: 'video' | 'file'; name: string; size: number; mime: string }
export type ChatUploadEvent = { progress: number } | { done: ChatUploadResult };

export interface ForwardResult {
  conversationId: string;
  status: 'sent' | 'error';
  message?: ChatMessage;
  error?: { code: string; message: string };
}

interface Ack<T> { ok: boolean; data?: T; error?: string; code?: string }

/**
 * One-to-one chat over the backend's `/chat` Socket.IO namespace (same JWT
 * handshake as the notifications socket), with REST for history and as the
 * fallback when the socket is down. The service owns the conversation list and
 * unread badge; components subscribe to the event streams for the open thread.
 */
@Injectable({ providedIn: 'root' })
export class ChatService {
  private api = inject(ApiService);
  private auth = inject(AuthService);

  private socket: Socket | null = null;
  private hasConnectedBefore = false;
  private lastAuthProbe = 0;

  conversations = signal<ChatConversation[]>([]);
  unreadCount = signal(0);
  /** Incoming message requests (not yet accepted), shown under the "Requests" tab. */
  requests = signal<ChatConversation[]>([]);
  requestCount = signal(0);
  connected = signal(false);
  /** True while the server may hold older conversations than the ones loaded. */
  hasMoreConversations = signal(false);
  loadingMoreConversations = signal(false);
  /** Users known to be online right now (seeded from conversations, kept live by `chat:presence`). */
  onlineIds = signal<ReadonlySet<string>>(new Set());

  /** A message was sent or received (including from this user's other devices). */
  message$ = new Subject<ChatMessage>();
  /** `readerId` read everything in the conversation up to `readAt`. */
  read$ = new Subject<{ conversationId: string; readerId: string; readAt: string }>();
  /** A message was edited or deleted (soft-deleted messages have `deletedAt`). */
  updated$ = new Subject<ChatMessage>();
  delivered$ = new Subject<{ conversationId: string; deliveredAt: string }>();
  typing$ = new Subject<{ conversationId: string; userId: string; typing: boolean }>();
  /** The socket reconnected after a drop (not the first connect): open threads should resync what they missed. */
  reconnected$ = new Subject<void>();
  /** A request was accepted / declined / re-opened (either side). */
  requestUpdated$ = new Subject<{ conversationId: string; status: string }>();

  /** The conversation the user is looking at; its incoming messages are not counted unread. */
  activeConversationId: string | null = null;

  private flags = inject(FeatureFlagsService);

  constructor() {
    this.auth.authStateChanges$.subscribe((user) => {
      // Chat switched off on the server: no socket, no polling (see FeatureFlagsService).
      if (user && this.flags.chatEnabled()) {
        this.connect();
        this.refresh();
      } else {
        this.disconnect();
        this.conversations.set([]);
        this.requests.set([]);
        this.requestCount.set(0);
        this.unreadCount.set(0);
      }
    });
  }

  private get myId(): string | undefined {
    return this.auth.currentUser()?.id;
  }

  refresh(): void {
    this.listConversations().subscribe({ error: () => {} });
    this.listRequests().subscribe({ error: () => {} });
    this.refreshUnread().subscribe({ error: () => {} });
  }

  private socketBinders: Array<(socket: Socket) => void> = [];

  /**
   * Lets another service (community group chat) attach its own listeners to this `/chat` connection instead of opening
   * a second socket. Runs now when the socket exists, and again every time a new socket is created (e.g. after sign-in).
   */
  bindSocket(binder: (socket: Socket) => void): void {
    this.socketBinders.push(binder);
    if (this.socket) binder(this.socket);
  }

  /** The live socket, or null while signed out. */
  get liveSocket(): Socket | null {
    return this.socket;
  }

  private connect(): void {
    if (this.socket) return;
    this.socket = io(`${environment.wsUrl}/chat`, {
      auth: (cb) => cb({ token: this.auth.getAccessToken() }),
      transports: ['websocket', 'polling'],
    });
    for (const bind of this.socketBinders) bind(this.socket);

    // First connect and every reconnect: catch up on anything missed offline.
    this.socket.on('connect', () => {
      this.connected.set(true);
      this.refresh();
      if (this.hasConnectedBefore) this.reconnected$.next();
      this.hasConnectedBefore = true;
    });
    this.socket.on('disconnect', () => this.connected.set(false));
    // A rejected handshake usually means an expired access token. Only the REST layer refreshes tokens, so make
    // one cheap authenticated call (the interceptor refreshes on 401); the next reconnect then reads the new token.
    this.socket.on('connect_error', () => {
      const now = Date.now();
      if (now - this.lastAuthProbe < 30_000) return;
      this.lastAuthProbe = now;
      this.refreshUnread().subscribe({ error: () => {} });
    });

    this.socket.on('chat:message', (m: ChatMessage) => {
      this.touchConversation(m);
      this.message$.next(m);
    });

    this.socket.on('chat:updated', (m: ChatMessage) => {
      // Patch the inbox preview in place when the edited/deleted message is the latest one; no refetch.
      this.conversations.update((list) => list.map((c) => c.id === m.conversationId && c.lastMessageAt === m.createdAt
        ? { ...c, lastMessagePreview: m.deletedAt ? 'Message deleted' : m.text.slice(0, 200) } : c));
      this.updated$.next(m);
    });

    this.socket.on('chat:presence', (e: { userId: string; online: boolean; lastActiveAt: string | null }) => {
      this.setOnline(e.userId, e.online);
      if (!e.online) {
        this.conversations.update((list) => list.map((c) => c.otherUser.id === e.userId
          ? { ...c, otherUser: { ...c.otherUser, online: false, lastActiveAt: e.lastActiveAt } } : c));
      }
    });

    this.socket.on('chat:read', (e: { conversationId: string; readerId: string; readAt: string }) => {
      if (e.readerId === this.myId) this.clearUnread(e.conversationId);
      this.read$.next(e);
    });
    this.socket.on('chat:request', () => this.refresh());
    this.socket.on('chat:request-updated', (e: { conversationId: string; status: string }) => {
      this.refresh();
      this.requestUpdated$.next(e);
    });
    this.socket.on('chat:delivered', (e: { conversationId: string; deliveredAt: string }) => this.delivered$.next(e));
    this.socket.on('chat:typing', (e: { conversationId: string; userId: string; typing: boolean }) => this.typing$.next(e));
  }

  /** True when the user can actually see this conversation (open AND the tab is in front). */
  private isViewing(conversationId: string): boolean {
    return this.activeConversationId === conversationId
      && (typeof document === 'undefined' || document.visibilityState === 'visible');
  }

  /** Moves a conversation to the front of the inbox for a new message and bumps unread counts. */
  private touchConversation(m: ChatMessage): void {
    const mine = m.senderId === this.myId;
    const known = this.conversations().some((c) => c.id === m.conversationId);
    if (!known) { this.refresh(); return; }
    const unread = !mine && !this.isViewing(m.conversationId);
    // A new message makes its conversation the newest: move it to the front (O(n), no re-sort).
    this.conversations.update((list) => {
      const i = list.findIndex((c) => c.id === m.conversationId);
      if (i < 0) return list;
      const c = list[i];
      const moved: ChatConversation = {
        ...c,
        lastMessagePreview: m.text ? m.text.slice(0, 200) : m.sharedReel ? '🎬 Reel' : this.attachmentPreview(m),
        lastMessageAt: m.createdAt,
        unreadCount: unread ? c.unreadCount + 1 : c.unreadCount,
      };
      return [moved, ...list.slice(0, i), ...list.slice(i + 1)];
    });
    if (unread) this.unreadCount.update((n) => n + 1);
  }

  private disconnect(): void {
    this.socket?.disconnect();
    this.socket = null;
    this.hasConnectedBefore = false;
    this.connected.set(false);
  }

  isOnline(userId: string | null | undefined): boolean {
    return !!userId && this.onlineIds().has(userId);
  }

  private setOnline(userId: string, online: boolean): void {
    this.onlineIds.update((set) => {
      const next = new Set(set);
      if (online) next.add(userId); else next.delete(userId);
      return next;
    });
  }

  private clearUnread(conversationId: string): void {
    const conv = this.conversations().find((c) => c.id === conversationId);
    if (!conv || conv.unreadCount === 0) return;
    this.conversations.update((list) => list.map((c) => c.id === conversationId ? { ...c, unreadCount: 0 } : c));
    this.unreadCount.update((n) => Math.max(0, n - conv.unreadCount));
  }

  // ── REST ──
  /** First page of the inbox (replaces what is loaded). `loadMoreConversations` appends older pages. */
  listConversations(): Observable<ChatConversation[]> {
    return this.api.get<ChatConversation[]>('/chat/conversations', { limit: CONVERSATION_PAGE }).pipe(tap((list) => {
      // Refreshing (e.g. after a reconnect) must not throw away older pages the user already scrolled through:
      // keep loaded rows that are older than everything in the fresh first page.
      const prev = this.conversations();
      const oldest = list.length >= CONVERSATION_PAGE ? list.at(-1)?.lastMessageAt ?? null : null;
      const tail = oldest
        ? prev.filter((c) => c.lastMessageAt && c.lastMessageAt < oldest && !list.some((l) => l.id === c.id))
        : [];
      this.conversations.set([...list, ...tail]);
      this.hasMoreConversations.set(tail.length > 0 ? this.hasMoreConversations() : list.length >= CONVERSATION_PAGE);
      // Replace (not merge) so a partner who went offline while we were away is cleared too.
      this.onlineIds.set(new Set(list.filter((c) => c.otherUser.online).map((c) => c.otherUser.id)));
    }));
  }

  loadMoreConversations(): void {
    const last = this.conversations().at(-1);
    if (!last?.lastMessageAt || this.loadingMoreConversations() || !this.hasMoreConversations()) return;
    this.loadingMoreConversations.set(true);
    this.api.get<ChatConversation[]>('/chat/conversations', { limit: CONVERSATION_PAGE, before: last.lastMessageAt }).subscribe({
      next: (page) => {
        this.conversations.update((list) => [...list, ...page.filter((p) => !list.some((c) => c.id === p.id))]);
        this.hasMoreConversations.set(page.length >= CONVERSATION_PAGE);
        this.onlineIds.update((set) => {
          const next = new Set(set);
          for (const c of page) if (c.otherUser.online) next.add(c.otherUser.id);
          return next;
        });
        this.loadingMoreConversations.set(false);
      },
      error: () => this.loadingMoreConversations.set(false),
    });
  }

  /** Incoming message requests, newest first. */
  listRequests(): Observable<ChatConversation[]> {
    return this.api.get<ChatConversation[]>('/chat/conversations', { limit: CONVERSATION_PAGE, box: 'requests' })
      .pipe(tap((list) => this.requests.set(list)));
  }

  refreshUnread(): Observable<{ count: number; requestCount: number }> {
    return this.api.get<{ count: number; requestCount: number }>('/chat/unread-count').pipe(tap((r) => {
      this.unreadCount.set(r.count);
      this.requestCount.set(r.requestCount ?? 0);
    }));
  }

  acceptRequest(conversationId: string): Observable<ChatConversation> {
    return this.api.post<ChatConversation>(`/chat/conversations/${conversationId}/accept`).pipe(tap(() => this.refresh()));
  }

  declineRequest(conversationId: string): Observable<unknown> {
    return this.api.post(`/chat/conversations/${conversationId}/decline`).pipe(tap(() => {
      this.requests.update((list) => list.filter((c) => c.id !== conversationId));
      this.refresh();
    }));
  }

  /** Blocks the other member from inside the thread (also declines a pending request and hides it). */
  blockFromChat(conversationId: string): Observable<unknown> {
    return this.api.post(`/chat/conversations/${conversationId}/block`).pipe(tap(() => {
      this.conversations.update((list) => list.filter((c) => c.id !== conversationId));
      this.requests.update((list) => list.filter((c) => c.id !== conversationId));
      this.refresh();
    }));
  }

  unblockFromChat(conversationId: string): Observable<unknown> {
    return this.api.delete(`/chat/conversations/${conversationId}/block`);
  }

  getConversation(id: string): Observable<ChatConversation> {
    return this.api.get<ChatConversation>(`/chat/conversations/${id}`);
  }

  startConversation(otherUserId: string, contextType: 'direct' | 'student_connect' = 'direct'): Observable<ChatConversation> {
    return this.api.post<ChatConversation>('/chat/conversations', { otherUserId, contextType });
  }

  /**
   * `beforeId` pages older than that message, `afterId` returns what came after it (oldest first, for resync).
   * Both compare (created_at, id) on the server, so equal timestamps are never skipped or repeated.
   */
  listMessages(conversationId: string, opts: { beforeId?: string; afterId?: string; limit?: number } = {}): Observable<ChatMessage[]> {
    return this.api.get<ChatMessage[]>(`/chat/conversations/${conversationId}/messages`, {
      beforeId: opts.beforeId, afterId: opts.afterId, limit: opts.limit ?? 30,
    });
  }

  // ── Realtime actions (REST fallback when the socket is down) ──
  /**
   * Sends over the socket, falling back to REST. Every attempt carries the same `clientId`, so when a socket ack
   * times out and the REST retry runs, the server returns the already-stored message instead of posting twice.
   */
  send(conversationId: string, text: string, attachment?: { url: string; name?: string; type: 'image' | 'video' | 'file' }, reelId?: string): Promise<ChatMessage> {
    const clientId = typeof crypto !== 'undefined' && 'randomUUID' in crypto ? crypto.randomUUID() : `c-${Date.now()}-${Math.random().toString(36).slice(2)}`;
    const viaRest = (): Promise<ChatMessage> => new Promise((resolve, reject) =>
      this.api.post<ChatMessage>(`/chat/conversations/${conversationId}/messages`, { text, attachment, reelId, clientId })
        .subscribe({
          next: (m) => { this.touchConversation(m); resolve(m); },
          error: reject,
        }));
    if (!this.socket?.connected) return viaRest();
    return new Promise((resolve, reject) => {
      this.socket!.timeout(10_000).emit('chat:send', { conversationId, text, attachment, reelId, clientId }, (err: Error | null, res: Ack<ChatMessage>) => {
        if (err) { viaRest().then(resolve, reject); return; } // no ack in time: retry idempotently
        if (!res?.ok || !res.data) reject(new Error(res?.error ?? 'send failed'));
        else resolve(res.data);
      });
    });
  }

  /** Forwards one message to up to 5 conversations at once; each target succeeds or fails independently. */
  forwardMessage(messageId: string, conversationIds: string[]): Observable<{ results: ForwardResult[] }> {
    const clientId = typeof crypto !== 'undefined' && 'randomUUID' in crypto ? crypto.randomUUID() : `c-${Date.now()}-${Math.random().toString(36).slice(2)}`;
    return this.api.post<{ results: ForwardResult[] }>(`/chat/messages/${messageId}/forward`, { conversationIds, clientId }).pipe(tap((res) => {
      for (const r of res.results) if (r.status === 'sent' && r.message) this.touchConversation(r.message);
    }));
  }

  editMessage(conversationId: string, messageId: string, text: string): Observable<ChatMessage> {
    return this.api.patch<ChatMessage>(`/chat/conversations/${conversationId}/messages/${messageId}`, { text });
  }

  deleteMessage(conversationId: string, messageId: string): Observable<ChatMessage> {
    return this.api.delete<ChatMessage>(`/chat/conversations/${conversationId}/messages/${messageId}`);
  }

  /** Uploads one image for a message; the returned path goes into `send(..., attachment)`. */
  uploadAttachment(file: File): Observable<{ path: string; originalname: string }> {
    return this.api.postWithFile<{ path: string; originalname: string }>('/upload', { folder: 'chat' }, [{ field: 'file', file }]);
  }

  /** Uploads a video or document (private storage); the returned `url` goes into `send(..., attachment)`. */
  uploadChatFile(file: File): Observable<ChatUploadEvent> {
    return this.api.postFileWithProgress<ChatUploadResult>('/chat/uploads', [{ field: 'file', file }]).pipe(
      map((e): ChatUploadEvent | null => {
        if (e.type === HttpEventType.UploadProgress) return { progress: e.total ? e.loaded / e.total : 0 };
        if (e.type === HttpEventType.Response && e.body) return { done: e.body };
        return null;
      }),
      filter((e): e is ChatUploadEvent => e !== null),
    );
  }

  /** A fresh link for a video/document (the one in the message expires after a few hours). */
  refreshAttachment(messageId: string): Observable<{ url: string }> {
    return this.api.get<{ url: string }>(`/chat/messages/${messageId}/attachment`);
  }

  /** Inbox preview for a message that has no text (mirrors the server's fallback). */
  private attachmentPreview(m: ChatMessage): string {
    const a = m.attachment;
    if (a?.type === 'video') return '🎥 Video';
    if (a?.type === 'file') return `📄 ${(a.name ?? 'Document').slice(0, 60)}`;
    return '📷 Photo';
  }

  /** Silences push for one conversation (this user only). */
  setMuted(conversationId: string, muted: boolean): Observable<{ muted: boolean }> {
    return this.api.put<{ muted: boolean }>(`/chat/conversations/${conversationId}/mute`, { muted }).pipe(tap(() =>
      this.conversations.update((list) => list.map((c) => c.id === conversationId ? { ...c, muted } : c))));
  }

  /** "Delete for me": removes the conversation from this user's inbox until a newer message arrives. */
  hideConversation(conversationId: string): Observable<unknown> {
    return this.api.delete(`/chat/conversations/${conversationId}`).pipe(tap(() => {
      this.clearUnread(conversationId);
      this.conversations.update((list) => list.filter((c) => c.id !== conversationId));
    }));
  }

  markRead(conversationId: string): void {
    this.clearUnread(conversationId);
    if (this.socket?.connected) {
      this.socket.emit('chat:read', { conversationId });
    } else {
      this.api.post(`/chat/conversations/${conversationId}/read`).subscribe({ error: () => {} });
    }
  }

  setTyping(conversationId: string, typing: boolean): void {
    if (this.socket?.connected) this.socket.emit('chat:typing', { conversationId, typing });
  }
}
