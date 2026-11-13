import { Injectable, inject, signal } from '@angular/core';
import { Observable, Subject, tap } from 'rxjs';
import { io, Socket } from 'socket.io-client';
import { ApiService } from './api.service';
import { AuthService } from './auth.service';
import { ChatConversation, ChatMessage } from '../models';
import { environment } from '../../../environments/environment';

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

  /** A message was sent or received (including from this user's other devices). */
  message$ = new Subject<ChatMessage>();
  /** `readerId` read everything in the conversation up to `readAt`. */
  read$ = new Subject<{ conversationId: string; readerId: string; readAt: string }>();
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
        this.conversations.update((list) => {
          const updated = list.map((c) => c.id !== m.conversationId ? c : {
            ...c,
            lastMessagePreview: m.text.slice(0, 200),
            lastMessageAt: m.createdAt,
            unreadCount: !mine && this.activeConversationId !== m.conversationId ? c.unreadCount + 1 : c.unreadCount,
          });
          return updated.sort((a, b) => (b.lastMessageAt ?? '').localeCompare(a.lastMessageAt ?? ''));
        });
        if (!mine && this.activeConversationId !== m.conversationId) this.unreadCount.update((n) => n + 1);
      }
      this.message$.next(m);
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

  private clearUnread(conversationId: string): void {
    const conv = this.conversations().find((c) => c.id === conversationId);
    if (!conv || conv.unreadCount === 0) return;
    this.conversations.update((list) => list.map((c) => c.id === conversationId ? { ...c, unreadCount: 0 } : c));
    this.unreadCount.update((n) => Math.max(0, n - conv.unreadCount));
  }

  // ── REST ──
  listConversations(): Observable<ChatConversation[]> {
    return this.api.get<ChatConversation[]>('/chat/conversations').pipe(tap((list) => this.conversations.set(list)));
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
  send(conversationId: string, text: string): Promise<ChatMessage> {
    if (!this.socket?.connected) {
      return new Promise((resolve, reject) =>
        this.api.post<ChatMessage>(`/chat/conversations/${conversationId}/messages`, { text })
          .subscribe({ next: resolve, error: reject }));
    }
    return new Promise((resolve, reject) => {
      this.socket!.timeout(10_000).emit('chat:send', { conversationId, text }, (err: Error | null, res: Ack<ChatMessage>) => {
        if (err || !res?.ok || !res.data) reject(err ?? new Error(res?.error ?? 'send failed'));
        else resolve(res.data);
      });
    });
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
