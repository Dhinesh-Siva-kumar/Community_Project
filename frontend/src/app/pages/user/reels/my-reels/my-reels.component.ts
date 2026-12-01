import { Component, OnDestroy, OnInit, inject, input, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { Subscription, timer } from 'rxjs';
import { MyReelsResponse, Reel, ReelStatus } from '../../../../core/models';
import { ReelService } from '../../../../core/services/reel.service';
import { ToastService } from '../../../../core/services/toast.service';
import { ReelUploadBannerComponent } from '../../../../shared/components/reel-upload-banner/reel-upload-banner.component';
import { ReelTileComponent } from '../reel-tile/reel-tile.component';

const PAGE_SIZE = 24;
const STATUS_FILTERS: ReelStatus[] = ['APPROVED', 'PENDING', 'DRAFT', 'PROCESSING', 'REJECTED', 'HIDDEN', 'FAILED'];

/**
 * The signed-in member's reels, embedded in the profile page:
 *  - `mode="mine"`  → everything they uploaded, with status badges, totals,
 *                     drafts, and edit / delete / retry;
 *  - `mode="saved"` → their private saved list (unsave only).
 */
@Component({
  selector: 'app-my-reels',
  standalone: true,
  imports: [RouterLink, TranslatePipe, ReelTileComponent, ReelUploadBannerComponent],
  templateUrl: './my-reels.component.html',
  styleUrls: ['./my-reels.component.scss'],
})
export class MyReelsComponent implements OnInit, OnDestroy {
  private reelService = inject(ReelService);
  private toast = inject(ToastService);

  readonly mode = input<'mine' | 'saved'>('mine');

  config = this.reelService.config;
  readonly statusFilters = STATUS_FILTERS;

  reels = signal<Reel[]>([]);
  loading = signal(true);
  loadFailed = signal(false);
  loadingMore = signal(false);
  page = signal(1);
  totalPages = signal(1);
  status = signal<ReelStatus | null>(null);
  statusCounts = signal<MyReelsResponse['statusCounts']>({});
  totals = signal<MyReelsResponse['totals'] | null>(null);
  confirmingDelete = signal<string | null>(null);
  working = signal<string | null>(null);

  private pollSub?: Subscription;

  ngOnInit(): void {
    this.reelService.loadConfig().subscribe(() => this.load());
  }

  ngOnDestroy(): void {
    this.pollSub?.unsubscribe();
  }

  load(): void {
    this.loading.set(true);
    this.loadFailed.set(false);
    this.page.set(1);
    this.fetch(1, false);
  }

  loadMore(): void {
    if (this.loadingMore() || this.page() >= this.totalPages()) return;
    this.loadingMore.set(true);
    this.fetch(this.page() + 1, true);
  }

  private fetch(page: number, append: boolean): void {
    const done = (data: Reel[], totalPages: number) => {
      this.reels.update((list) => (append ? [...list, ...data] : data));
      this.page.set(page);
      this.totalPages.set(totalPages);
      this.loading.set(false);
      this.loadingMore.set(false);
      this.watchProcessing();
    };
    const failed = () => {
      this.loadFailed.set(!append);
      this.loading.set(false);
      this.loadingMore.set(false);
    };

    if (this.mode() === 'saved') {
      this.reelService.getSaved({ page, limit: PAGE_SIZE }).subscribe({ next: (res) => done(res.data, res.totalPages), error: failed });
      return;
    }
    this.reelService.getMine({ page, limit: PAGE_SIZE, status: this.status() ?? undefined }).subscribe({
      next: (res) => {
        this.statusCounts.set(res.statusCounts);
        this.totals.set(res.totals);
        done(res.data, res.totalPages);
      },
      error: failed,
    });
  }

  /** While something is still being transcoded, refresh so its tile updates on its own. */
  private watchProcessing(): void {
    this.pollSub?.unsubscribe();
    if (this.mode() !== 'mine' || !this.reels().some((r) => r.status === 'PROCESSING')) return;
    this.pollSub = timer(5000).subscribe(() => {
      const processing = this.reels().filter((r) => r.status === 'PROCESSING');
      let pending = processing.length;
      for (const reel of processing) {
        this.reelService.getReel(reel.id).subscribe({
          next: (fresh) => this.reels.update((list) => list.map((r) => (r.id === fresh.id ? fresh : r))),
          complete: () => {
            pending -= 1;
            if (!pending) this.watchProcessing();
          },
          error: () => {
            pending -= 1;
            if (!pending) this.watchProcessing();
          },
        });
      }
    });
  }

  filterBy(status: ReelStatus | null): void {
    if (status === this.status()) return;
    this.status.set(status);
    this.load();
  }

  totalCount(): number {
    return Object.values(this.statusCounts()).reduce((sum, n) => sum + (n ?? 0), 0);
  }

  /** Two-step delete: the first tap arms it, the second confirms. */
  remove(reel: Reel): void {
    if (this.confirmingDelete() !== reel.id) {
      this.confirmingDelete.set(reel.id);
      return;
    }
    this.working.set(reel.id);
    this.reelService.remove(reel.id).subscribe({
      next: () => {
        this.reels.update((list) => list.filter((r) => r.id !== reel.id));
        this.statusCounts.update((counts) => ({ ...counts, [reel.status]: Math.max(0, (counts[reel.status] ?? 1) - 1) }));
        this.toast.success('user.reels.toast.deleted');
        this.working.set(null);
        this.confirmingDelete.set(null);
      },
      error: () => {
        this.toast.error('user.reels.toast.actionFailed');
        this.working.set(null);
        this.confirmingDelete.set(null);
      },
    });
  }

  cancelDelete(): void {
    this.confirmingDelete.set(null);
  }

  retry(reel: Reel): void {
    this.working.set(reel.id);
    this.reelService.retry(reel.id).subscribe({
      next: (fresh) => {
        this.reels.update((list) => list.map((r) => (r.id === fresh.id ? fresh : r)));
        this.working.set(null);
        this.watchProcessing();
      },
      error: () => {
        this.toast.error('user.reels.create.error.retry');
        this.working.set(null);
      },
    });
  }

  unsave(reel: Reel): void {
    this.working.set(reel.id);
    this.reelService.unsave(reel.id).subscribe({
      next: () => {
        this.reels.update((list) => list.filter((r) => r.id !== reel.id));
        this.toast.success('user.reels.toast.unsaved');
        this.working.set(null);
      },
      error: () => {
        this.toast.error('user.reels.toast.actionFailed');
        this.working.set(null);
      },
    });
  }

  compact(value: number): string {
    if (value >= 1_000_000) return `${(value / 1_000_000).toFixed(1).replace(/\.0$/, '')}M`;
    if (value >= 1_000) return `${(value / 1_000).toFixed(1).replace(/\.0$/, '')}K`;
    return String(value);
  }
}
