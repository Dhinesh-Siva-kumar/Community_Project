import { Component, DestroyRef, OnDestroy, OnInit, computed, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { DecimalPipe } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, RouterLink } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { Observable } from 'rxjs';
import { Reel, ReelAdminStats, ReelCategory, ReelStatus } from '../../../core/models';
import { ReelService } from '../../../core/services/reel.service';
import { ToastService } from '../../../core/services/toast.service';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { LocalizedDatePipe } from '../../../shared/pipes/localized-date.pipe';
import { AdminReelCategoriesComponent } from './admin-reel-categories.component';
import { AdminReelMusicComponent } from './admin-reel-music.component';

type StatusFilter = ReelStatus | 'ALL';
/** Actions that ask the admin for an (optional) reason before running. */
type ReasonAction = 'reject' | 'hide' | 'remove';

const PAGE_SIZE = 12;

/** The three views of /admin/reels, selected with ?view=. */
export type AdminReelsView = 'reels' | 'music' | 'categories';
const VIEWS: AdminReelsView[] = ['reels', 'music', 'categories'];

type StatTone = 'amber' | 'green' | 'red' | 'blue' | 'violet' | 'sky';

/** One summary tile; tiles with a `go` filter the list below when clicked. */
interface StatCard {
  key: string;
  icon: string;
  value: number;
  tone: StatTone;
  /** Draws attention (non-zero queue / reports / failures). */
  alert?: boolean;
  go?: 'pending' | 'live' | 'reported' | 'failed';
}

/**
 * Admin console for reels, in three views (?view=): the moderation queue
 * (Pending is the default), the music library and the categories. Every
 * action is permission-checked and audit-logged on the server.
 * Every action here is permission-checked and audit-logged on the server.
 */
@Component({
  selector: 'app-admin-reels',
  standalone: true,
  imports: [DecimalPipe, FormsModule, TranslatePipe, ImageUrlPipe, LocalizedDatePipe, AdminReelMusicComponent, AdminReelCategoriesComponent, RouterLink],
  templateUrl: './admin-reels.component.html',
  styleUrls: ['./admin-reels.component.scss'],
})
export class AdminReelsComponent implements OnInit, OnDestroy {
  private reelService = inject(ReelService);
  private toast = inject(ToastService);
  private route = inject(ActivatedRoute);
  private destroyRef = inject(DestroyRef);

  readonly views: { id: AdminReelsView; icon: string; label: string }[] = [
    { id: 'reels', icon: 'bi-camera-reels', label: 'admin.reels.views.reels' },
    { id: 'music', icon: 'bi-music-note-beamed', label: 'admin.reels.views.music' },
    { id: 'categories', icon: 'bi-tags', label: 'admin.reels.views.categories' },
  ];
  view = signal<AdminReelsView>('reels');

  readonly statuses: StatusFilter[] = ['PENDING', 'APPROVED', 'HIDDEN', 'REJECTED', 'DRAFT', 'PROCESSING', 'FAILED', 'ALL'];

  enabled = signal<boolean | null>(null);
  stats = signal<ReelAdminStats | null>(null);
  categories = signal<ReelCategory[]>([]);

  status = signal<StatusFilter>('PENDING');
  search = signal('');
  categoryId = signal<number | null>(null);
  reportedOnly = signal(false);

  reels = signal<Reel[]>([]);
  loading = signal(true);
  loadFailed = signal(false);
  page = signal(1);
  totalPages = signal(1);
  total = signal(0);

  /** Reel whose video is currently loaded in the card (one at a time). */
  playing = signal<string | null>(null);
  working = signal<string | null>(null);
  reasonFor = signal<{ reel: Reel; action: ReasonAction } | null>(null);
  reasonText = signal('');

  /** Placeholder cards while a page loads. */
  readonly skeletons = [1, 2, 3, 4];

  readonly statCards = computed<StatCard[]>(() => {
    const s = this.stats();
    if (!s) return [];
    const pending = s.byStatus['PENDING'] ?? 0;
    return [
      { key: 'pending', icon: 'bi-hourglass-split', value: pending, tone: 'amber', alert: pending > 0, go: 'pending' },
      { key: 'live', icon: 'bi-broadcast', value: s.byStatus['APPROVED'] ?? 0, tone: 'green', go: 'live' },
      { key: 'reports', icon: 'bi-flag', value: s.pendingReports, tone: 'red', alert: s.pendingReports > 0, go: 'reported' },
      { key: 'uploads7', icon: 'bi-cloud-arrow-up', value: s.uploadsLast7Days, tone: 'blue' },
      { key: 'views', icon: 'bi-eye', value: s.totals.views, tone: 'violet' },
      { key: 'queue', icon: 'bi-gear-wide-connected', value: s.processingQueue, tone: 'sky' },
      { key: 'failures7', icon: 'bi-exclamation-octagon', value: s.processingFailuresLast7Days, tone: 'red', alert: s.processingFailuresLast7Days > 0, go: 'failed' },
    ];
  });

  private searchTimer?: ReturnType<typeof setTimeout>;

  ngOnInit(): void {
    this.route.queryParamMap.pipe(takeUntilDestroyed(this.destroyRef)).subscribe((params) => {
      const view = params.get('view') as AdminReelsView | null;
      this.view.set(view && VIEWS.includes(view) ? view : 'reels');
    });
    // Deep link from Reported Content: /admin/reels?reported=true
    if (this.route.snapshot.queryParamMap.get('reported') === 'true') {
      this.reportedOnly.set(true);
      this.status.set('ALL');
    }
    this.reelService.loadConfig().subscribe((config) => {
      this.enabled.set(!!config?.enabled);
      if (!config?.enabled) {
        this.loading.set(false);
        return;
      }
      this.loadStats();
      this.loadCategories();
      this.load(1);
    });
  }

  ngOnDestroy(): void {
    clearTimeout(this.searchTimer);
  }

  pendingCount(): number {
    return this.stats()?.byStatus['PENDING'] ?? 0;
  }

  private loadStats(): void {
    this.reelService.adminStats().subscribe({ next: (stats) => this.stats.set(stats), error: () => undefined });
  }

  /** Also called when the Categories view changes something, for the filter. */
  loadCategories(): void {
    this.reelService.getCategories(true).subscribe({ next: (list) => this.categories.set(list), error: () => undefined });
  }

  load(page = this.page()): void {
    this.loading.set(true);
    this.loadFailed.set(false);
    this.playing.set(null);
    const status = this.status();
    this.reelService
      .adminList({
        status: status === 'ALL' ? undefined : status,
        search: this.search().trim() || undefined,
        categoryId: this.categoryId() ?? undefined,
        reported: this.reportedOnly() || undefined,
        page,
        limit: PAGE_SIZE,
      })
      .subscribe({
        next: (res) => {
          this.reels.set(res.data);
          this.page.set(res.page);
          this.totalPages.set(Math.max(1, res.totalPages));
          this.total.set(res.total);
          this.loading.set(false);
        },
        error: () => {
          this.loadFailed.set(true);
          this.loading.set(false);
        },
      });
  }

  // ── Filters ──────────────────────────────────────────────────────────────

  setStatus(status: StatusFilter): void {
    if (status === this.status()) return;
    this.status.set(status);
    this.load(1);
  }

  onSearch(value: string): void {
    this.search.set(value);
    clearTimeout(this.searchTimer);
    this.searchTimer = setTimeout(() => this.load(1), 350);
  }

  onCategory(value: string): void {
    this.categoryId.set(value ? Number(value) : null);
    this.load(1);
  }

  toggleReported(): void {
    this.reportedOnly.update((v) => !v);
    this.load(1);
  }

  /** Stat tiles double as shortcuts to the matching list. */
  openStat(card: StatCard): void {
    if (!card.go) return;
    const reported = card.go === 'reported';
    const status: StatusFilter = card.go === 'pending' ? 'PENDING' : card.go === 'live' ? 'APPROVED' : card.go === 'failed' ? 'FAILED' : 'ALL';
    if (status === this.status() && reported === this.reportedOnly()) return;
    this.status.set(status);
    this.reportedOnly.set(reported);
    this.load(1);
  }

  isStatActive(card: StatCard): boolean {
    switch (card.go) {
      case 'pending': return this.status() === 'PENDING' && !this.reportedOnly();
      case 'live': return this.status() === 'APPROVED' && !this.reportedOnly();
      case 'failed': return this.status() === 'FAILED' && !this.reportedOnly();
      case 'reported': return this.reportedOnly();
      default: return false;
    }
  }

  initial(reel: Reel): string {
    return (this.name(reel) || '?').trim().charAt(0).toUpperCase();
  }

  statusCount(status: StatusFilter): number | null {
    const byStatus = this.stats()?.byStatus;
    if (!byStatus || status === 'ALL') return null;
    return byStatus[status] ?? 0;
  }

  // ── Moderation actions ───────────────────────────────────────────────────

  private run(reel: Reel, request: Observable<unknown>, successKey: string): void {
    this.working.set(reel.id);
    request.subscribe({
      next: () => {
        this.toast.success(successKey);
        this.working.set(null);
        this.reasonFor.set(null);
        this.reasonText.set('');
        this.loadStats();
        // Keep the sidebar badge in step with the queue without a navigation.
        this.reelService.refreshPendingCount();
        // Reload so a reel that no longer matches the filter leaves the list.
        this.load(this.reels().length === 1 && this.page() > 1 ? this.page() - 1 : this.page());
      },
      error: (err) => {
        this.toast.error(err?.error?.code === 'REEL_INVALID_STATE' ? 'admin.reels.toast.invalidState' : 'admin.reels.toast.failed');
        this.working.set(null);
      },
    });
  }

  approve(reel: Reel): void {
    this.run(reel, this.reelService.approve(reel.id), 'admin.reels.toast.approved');
  }

  unhide(reel: Reel): void {
    this.run(reel, this.reelService.unhide(reel.id), 'admin.reels.toast.unhidden');
  }

  toggleFeatured(reel: Reel): void {
    this.run(
      reel,
      this.reelService.setFeatured(reel.id, !reel.isFeatured),
      reel.isFeatured ? 'admin.reels.toast.unfeatured' : 'admin.reels.toast.featuredOn',
    );
  }

  askReason(reel: Reel, action: ReasonAction): void {
    this.reasonText.set('');
    this.reasonFor.set({ reel, action });
  }

  cancelReason(): void {
    this.reasonFor.set(null);
    this.reasonText.set('');
  }

  confirmReason(): void {
    const pending = this.reasonFor();
    if (!pending) return;
    const reason = this.reasonText().trim() || undefined;
    const { reel, action } = pending;
    if (action === 'reject') this.run(reel, this.reelService.reject(reel.id, reason), 'admin.reels.toast.rejected');
    else if (action === 'hide') this.run(reel, this.reelService.hide(reel.id, reason), 'admin.reels.toast.hidden');
    else this.run(reel, this.reelService.remove(reel.id, reason), 'admin.reels.toast.removed');
  }

  play(reel: Reel): void {
    this.playing.set(this.playing() === reel.id ? null : reel.id);
  }

  name(reel: Reel): string {
    return reel.user.displayName || reel.user.userName;
  }

  seconds(reel: Reel): string {
    return reel.durationMs ? `${Math.round(reel.durationMs / 1000)}s` : '—';
  }
}
