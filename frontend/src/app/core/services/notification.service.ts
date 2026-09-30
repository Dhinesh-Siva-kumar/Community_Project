import { Injectable, inject, signal, OnDestroy } from '@angular/core';
import { Observable, Subject, Subscription, interval, tap, map } from 'rxjs';
import { io, Socket } from 'socket.io-client';
import { ApiService } from './api.service';
import { AuthService } from './auth.service';
import { ToastService } from './toast.service';
import { Notification, NotificationPreferences, PaginatedResponse } from '../models';
import { environment } from '../../../environments/environment';

function normalize(n: any): Notification {
  return { ...n, isRead: n.isRead ?? n.is_read ?? false };
}

@Injectable({ providedIn: 'root' })
export class NotificationService implements OnDestroy {
  private api = inject(ApiService);
  private authService = inject(AuthService);
  private toastService = inject(ToastService);

  private socket: Socket | null = null;
  /** Safety-net poll — the socket is the primary live-update channel, but a
   * dropped/missed event (backgrounded tab, flaky network, reconnect race)
   * would otherwise leave the badge stale until next login. Started on
   * login, stopped on logout, alongside the socket connection itself. */
  private pollSub: Subscription | null = null;

  /** Latest page of notifications — enough to back the bell dropdown panel. */
  notifications = signal<Notification[]>([]);
  /** Authoritative unread count — sourced from GET /notifications/unread-count, not derived from `notifications` (which is only ever one page). */
  unreadCount = signal<number>(0);

  /** Student Connect chat messages ride this same socket/notification pipe
   * (see backend student-connect.service.ts's sendChatMessage) — filtered
   * out of the generic `notification` event here and re-published on this
   * subject so a ChatService/component can react without opening a second
   * socket connection. */
  studentChatMessage$ = new Subject<Notification>();

  constructor() {
    this.authService.authStateChanges$.subscribe((user) => {
      if (user) {
        this.connect();
        this.getNotifications().subscribe({ error: () => {} });
        this.refreshUnreadCount().subscribe({ error: () => {} });
        this.startPolling();
      } else {
        this.disconnect();
        this.stopPolling();
        this.notifications.set([]);
        this.unreadCount.set(0);
      }
    });

    // Catches the common "left the tab open in the background" case — a
    // socket event can be missed while backgrounded/throttled, so resync
    // the moment the tab is looked at again rather than waiting on the
    // next poll tick or a fresh socket event.
    if (typeof document !== 'undefined') {
      document.addEventListener('visibilitychange', () => {
        if (document.visibilityState === 'visible' && this.authService.isAuthenticated()) {
          this.refreshUnreadCount().subscribe({ error: () => {} });
        }
      });
    }
  }

  private startPolling(): void {
    this.stopPolling();
    this.pollSub = interval(60_000).subscribe(() => {
      this.refreshUnreadCount().subscribe({ error: () => {} });
    });
  }

  private stopPolling(): void {
    this.pollSub?.unsubscribe();
    this.pollSub = null;
  }

  connect(): void {
    if (this.socket?.connected) {
      return;
    }

    this.socket = io(environment.wsUrl, {
      // A function (not a plain object) so every reconnect attempt re-reads
      // the current token from storage instead of replaying a possibly
      // rotated/expired one captured at the first connect.
      auth: (cb) => cb({ token: this.authService.getAccessToken() }),
      transports: ['websocket', 'polling'],
    });

    this.socket.on('connect', () => {
      console.log('Notification socket connected');
      // Fires on the FIRST connect and on every reconnect after a drop —
      // this is the actual fix for the unread count going stale: without
      // it, anything created server-side while the socket was disconnected
      // (network drop, backgrounded tab, reconnect race) was silently lost
      // until the next full login. Re-syncing both the list and the count
      // here means a reconnect always catches up.
      this.getNotifications().subscribe({ error: () => {} });
      this.refreshUnreadCount().subscribe({ error: () => {} });
    });

    this.socket.on('notification', (notification: any) => {
      const n = normalize(notification);
      this.notifications.update((current) => {
        // Aggregated updates (likes/comments) arrive with the same id as an
        // existing row — replace it in place instead of duplicating.
        const idx = current.findIndex((c) => c.id === n.id);
        if (idx !== -1) {
          const next = [...current];
          next[idx] = n;
          return next;
        }
        return [n, ...current];
      });
      this.refreshUnreadCount().subscribe({ error: () => {} });
      this.toastService.info(n.message);

      if (n.type === 'STUDENT_CHAT_MESSAGE') {
        this.studentChatMessage$.next(n);
      }
    });

    this.socket.on('connect_error', (err: Error) => {
      console.warn('Notification socket connect error:', err.message);
    });

    this.socket.on('disconnect', () => {
      console.log('Notification socket disconnected');
    });
  }

  disconnect(): void {
    if (this.socket) {
      this.socket.disconnect();
      this.socket = null;
    }
  }

  /** Populates the shared `notifications` signal (bell panel content) — first page only. */
  getNotifications(): Observable<Notification[]> {
    return this.api.get<{ data: any[] }>('/notifications').pipe(
      map((res) => (res.data ?? []).map(normalize)),
      tap((list) => this.notifications.set(list)),
    );
  }

  /** Full paginated fetch for the dedicated notifications page — does not touch the shared signals. */
  getNotificationsPage(page: number, limit: number): Observable<PaginatedResponse<Notification>> {
    return this.api.get<PaginatedResponse<any>>('/notifications', { page, limit }).pipe(
      map((res) => ({ ...res, data: (res.data ?? []).map(normalize) })),
    );
  }

  refreshUnreadCount(): Observable<{ count: number }> {
    return this.api.get<{ count: number }>('/notifications/unread-count').pipe(
      tap((res) => this.unreadCount.set(res.count)),
    );
  }

  markAsRead(id: string): Observable<Notification> {
    return this.api.put<Notification>(`/notifications/${id}/read`).pipe(
      tap(() => {
        this.notifications.update((current) =>
          current.map((n) => (n.id === id ? { ...n, isRead: true } : n))
        );
        this.unreadCount.update((count) => Math.max(0, count - 1));
      })
    );
  }

  markAllAsRead(): Observable<void> {
    return this.api.put<void>('/notifications/read-all').pipe(
      tap(() => {
        this.notifications.update((current) =>
          current.map((n) => ({ ...n, isRead: true }))
        );
        this.unreadCount.set(0);
      })
    );
  }

  getPreferences(): Observable<NotificationPreferences> {
    return this.api.get<NotificationPreferences>('/notifications/preferences');
  }

  updatePreferences(data: Partial<NotificationPreferences>): Observable<NotificationPreferences> {
    return this.api.put<NotificationPreferences>('/notifications/preferences', data);
  }

  ngOnDestroy(): void {
    this.disconnect();
    this.stopPolling();
  }
}
