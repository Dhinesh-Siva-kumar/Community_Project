import { Component, OnInit, computed, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { NotificationService } from '../../../core/services/notification.service';
import { Notification } from '../../../core/models';
import { notificationIcon, notificationColor, notificationBgColor, notificationRoute } from '../../../shared/utils/notification-display';
import { timeAgo } from '../../../shared/utils/time-ago';
import { TranslatePipe } from '@ngx-translate/core';
import { NotificationTextPipe } from '../../../shared/pipes/notification-text.pipe';

type ReadFilter = 'all' | 'unread';

@Component({
  selector: 'app-notifications',
  standalone: true,
  imports: [RouterLink, TranslatePipe, NotificationTextPipe],
  templateUrl: './notifications.component.html',
  styleUrls: ['./notifications.component.scss'],
})
export class NotificationsComponent implements OnInit {
  private notificationService = inject(NotificationService);
  private router = inject(Router);

  // Mounted at both /admin/notifications and /user/notifications — same
  // role-detection convention as pages/shared/community-detail.
  isAdmin = computed(() => this.router.url.startsWith('/admin'));

  items = signal<Notification[]>([]);
  loading = signal(true);
  loadingMore = signal(false);
  filter = signal<ReadFilter>('all');
  page = signal(1);
  readonly pageSize = 20;
  hasMore = signal(false);

  filteredItems = computed(() =>
    this.filter() === 'unread' ? this.items().filter((n) => !n.isRead) : this.items()
  );

  ngOnInit(): void {
    this.load();
  }

  setFilter(filter: ReadFilter): void {
    if (this.filter() === filter) return;
    this.filter.set(filter);
  }

  private load(): void {
    this.loading.set(true);
    this.page.set(1);
    this.notificationService.getNotificationsPage(1, this.pageSize).subscribe({
      next: (res) => {
        this.items.set(res.data);
        this.hasMore.set(res.page < res.totalPages);
        this.loading.set(false);
      },
      error: () => this.loading.set(false),
    });
  }

  loadMore(): void {
    if (!this.hasMore() || this.loadingMore()) return;
    const nextPage = this.page() + 1;
    this.loadingMore.set(true);
    this.notificationService.getNotificationsPage(nextPage, this.pageSize).subscribe({
      next: (res) => {
        this.items.update((list) => [...list, ...res.data]);
        this.page.set(nextPage);
        this.hasMore.set(res.page < res.totalPages);
        this.loadingMore.set(false);
      },
      error: () => this.loadingMore.set(false),
    });
  }

  markAllRead(): void {
    this.notificationService.markAllAsRead().subscribe({
      next: () => this.items.update((list) => list.map((n) => ({ ...n, isRead: true }))),
      error: () => {},
    });
  }

  icon(n: Notification): string {
    return notificationIcon(n.type);
  }

  color(n: Notification): string {
    return notificationColor(n.type);
  }

  bgColor(n: Notification): string {
    return notificationBgColor(n.type);
  }

  relativeTime(n: Notification): string {
    return timeAgo(n.createdAt);
  }

  open(n: Notification): void {
    if (!n.isRead) {
      this.notificationService.markAsRead(n.id).subscribe({
        next: () => this.items.update((list) => list.map((x) => (x.id === n.id ? { ...x, isRead: true } : x))),
        error: () => {},
      });
    }

    const route = notificationRoute(n.type, n.relatedEntityId, this.isAdmin());
    if (route) {
      this.router.navigate(route.path, route.queryParams ? { queryParams: route.queryParams } : {});
    }
  }
}
