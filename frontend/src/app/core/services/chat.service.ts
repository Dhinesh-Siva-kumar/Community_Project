import { Injectable, inject, signal } from '@angular/core';
import { Observable, Subject, tap } from 'rxjs';
import { io, Socket } from 'socket.io-client';
import { ApiService } from './api.service';
import { AuthService } from './auth.service';
import { ChatConversation, ChatMessage } from '../models';
import { environment } from '../../../environments/environment';

const CONVERSATION_PAGE = 30;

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

  conversations = signal<ChatConversation[]>([]);
  unreadCount = signal(0);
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

  /** The conversation the user is looking at; its incoming messages are not counted unread. */
  activeConversationId: string | null = null;

  constructor() {
    this.auth.authStateChanges$.subscribe((user) => {
      if (user) {
        this.connect();
        this.refresh();
      } else {
        this.disconnect();
        this.conversations.set([]);
        this.unreadCount.set(0);
      }
    });
  }

  private get myId(): string | undefined {
    return this.auth.currentUser()?.id;
  }

  refresh(): void {
    this.listConversations().subscribe({ error: () => {} });
    this.refreshUnread().subscribe({ error: () => {} });
  }

  private connect(): void {
    if (this.socket) return;
    this.socket = io(`${environment.wsUrl}/chat`, {
      auth: (cb) => cb({ token: this.auth.getAccessToken() }),
      transports: ['websocket', 'polling'],
    });

    // First connect and every reconnect: catch up on anything missed offline.
    this.socket.on('connect', () => {
      this.connected.set(true);
      this.refresh();
    });
    this.socket.on('disconnect', () => this.connected.set(false));

    this.socket.on('chat:message', (m: ChatMessage) => {
      const mine = m.senderId === this.myId;
      const known = this.conversations().some((c) => c.id === m.conversationId);
      if (!known) {
        this.refresh();
      } else {
        // A new message makes its conversation the newest: move it to the front (O(n), no re-sort).
        this.conversations.update((list) => {
          const i = list.findIndex((c) => c.id === m.conversationId);
          if (i < 0) return list;
          const c = list[i];
          const moved: ChatConversation = {
            ...c,
            lastMessagePreview: m.text ? m.text.slice(0, 200) : '📷 Photo',
            lastMessageAt: m.createdAt,
            unreadCount: !mine && this.activeConversationId !== m.conversationId ? c.unreadCount + 1 : c.unreadCount,
          };
          return [moved, ...list.slice(0, i), ...list.slice(i + 1)];
        });
        if (!mine && this.activeConversationId !== m.conversationId) this.unreadCount.update((n) => n + 1);
      }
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
    this.socket.on('chat:delivered', (e: { conversationId: string; deliveredAt: string }) => this.delivered$.next(e));
    this.socket.on('chat:typing', (e: { conversationId: string; userId: string; typing: boolean }) => this.typing$.next(e));
  }

  private disconnect(): void {
    this.socket?.disconnect();
    this.socket = null;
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
      this.conversations.set(list);
      this.hasMoreConversations.set(list.length >= CONVERSATION_PAGE);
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

  refreshUnread(): Observable<{ count: number }> {
    return this.api.get<{ count: number }>('/chat/unread-count').pipe(tap((r) => this.unreadCount.set(r.count)));
  }

  getConversation(id: string): Observable<ChatConversation> {
    return this.api.get<ChatConversation>(`/chat/conversations/${id}`);
  }

  startConversation(otherUserId: string, contextType: 'direct' | 'student_connect' = 'direct'): Observable<ChatConversation> {
    return this.api.post<ChatConversation>('/chat/conversations', { otherUserId, contextType });
  }

  listMessages(conversationId: string, before?: string, limit = 30): Observable<ChatMessage[]> {
    return this.api.get<ChatMessage[]>(`/chat/conversations/${conversationId}/messages`, { before, limit });
  }

  // ── Realtime actions (REST fallback when the socket is down) ──
  send(conversationId: string, text: string, attachment?: { url: string; name?: string; type: 'image' }, reelId?: string): Promise<ChatMessage> {
    if (!this.socket?.connected) {
      return new Promise((resolve, reject) =>
        this.api.post<ChatMessage>(`/chat/conversations/${conversationId}/messages`, { text, attachment, reelId })
          .subscribe({ next: resolve, error: reject }));
    }
    return new Promise((resolve, reject) => {
      this.socket!.timeout(10_000).emit('chat:send', { conversationId, text, attachment, reelId }, (err: Error | null, res: Ack<ChatMessage>) => {
        if (err || !res?.ok || !res.data) reject(err ?? new Error(res?.error ?? 'send failed'));
        else resolve(res.data);
      });
    });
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
