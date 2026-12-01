import { Component, OnInit, computed, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { Reel, ReelExplore } from '../../../../core/models';
import { ReelService } from '../../../../core/services/reel.service';
import { ReelUploadBannerComponent } from '../../../../shared/components/reel-upload-banner/reel-upload-banner.component';
import { ReelTileComponent } from '../reel-tile/reel-tile.component';

/**
 * Discover reels: featured + trending when nothing is selected, otherwise the
 * results for a keyword, hashtag and/or category. The filters live in the URL
 * (`?q=&hashtag=&categoryId=`) so a search can be linked to and the hashtag /
 * category chips in the feed land here already filtered.
 */
@Component({
  selector: 'app-reels-explore',
  standalone: true,
  imports: [FormsModule, RouterLink, TranslatePipe, ReelTileComponent, ReelUploadBannerComponent],
  templateUrl: './reels-explore.component.html',
  styleUrls: ['./reels-explore.component.scss'],
})
export class ReelsExploreComponent implements OnInit {
  private reelService = inject(ReelService);
  private route = inject(ActivatedRoute);
  private router = inject(Router);

  /** `/user/reels` normally; `/admin/reels/watch` when the admin console reuses this page (see app.routes.ts). */
  base = (this.route.snapshot.data['base'] as string | undefined) ?? '/user/reels';

  explore = signal<ReelExplore | null>(null);
  exploreFailed = signal(false);

  term = signal('');
  q = signal('');
  hashtag = signal<string | null>(null);
  categoryId = signal<number | null>(null);

  results = signal<Reel[]>([]);
  nextCursor = signal<string | null>(null);
  searching = signal(false);
  loadingMore = signal(false);
  searchFailed = signal(false);

  filtered = computed(() => !!this.q() || !!this.hashtag() || this.categoryId() !== null);
  categoryName = computed(() => this.explore()?.categories.find((c) => c.id === this.categoryId())?.name ?? null);

  constructor() {
    this.route.queryParamMap.pipe(takeUntilDestroyed()).subscribe((params) => {
      const categoryId = Number(params.get('categoryId'));
      this.q.set((params.get('q') ?? '').trim());
      this.term.set(this.q());
      this.hashtag.set(params.get('hashtag')?.replace(/^#+/, '') || null);
      this.categoryId.set(Number.isInteger(categoryId) && categoryId > 0 ? categoryId : null);
      if (this.filtered()) this.runSearch();
    });
  }

  ngOnInit(): void {
    this.reelService.loadConfig().subscribe((config) => {
      if (!config?.enabled) {
        this.router.navigate(['/home']);
        return;
      }
      this.loadExplore();
    });
  }

  loadExplore(): void {
    this.exploreFailed.set(false);
    this.reelService.getExplore().subscribe({
      next: (data) => this.explore.set(data),
      error: () => this.exploreFailed.set(true),
    });
  }

  private runSearch(): void {
    this.searching.set(true);
    this.searchFailed.set(false);
    this.results.set([]);
    this.nextCursor.set(null);
    this.reelService.search({ q: this.q(), hashtag: this.hashtag() ?? undefined, categoryId: this.categoryId() }).subscribe({
      next: (page) => {
        this.results.set(page.data);
        this.nextCursor.set(page.nextCursor);
        this.searching.set(false);
      },
      error: () => {
        this.searchFailed.set(true);
        this.searching.set(false);
      },
    });
  }

  retrySearch(): void {
    this.runSearch();
  }

  loadMore(): void {
    const cursor = this.nextCursor();
    if (!cursor || this.loadingMore()) return;
    this.loadingMore.set(true);
    this.reelService
      .search({ q: this.q(), hashtag: this.hashtag() ?? undefined, categoryId: this.categoryId(), cursor })
      .subscribe({
        next: (page) => {
          this.results.update((list) => [...list, ...page.data]);
          this.nextCursor.set(page.nextCursor);
          this.loadingMore.set(false);
        },
        error: () => this.loadingMore.set(false),
      });
  }

  // ── Filters (all go through the URL) ─────────────────────────────────────

  private navigate(params: Record<string, string | number | null>): void {
    this.router.navigate([], { relativeTo: this.route, queryParams: params, queryParamsHandling: 'merge' });
  }

  submitSearch(): void {
    const value = this.term().trim();
    // "#pongal" typed into the box is a hashtag search.
    if (/^#[\p{L}\p{M}\p{N}_]+$/u.test(value)) this.navigate({ q: null, hashtag: value.slice(1) });
    else this.navigate({ q: value || null });
  }

  pickCategory(id: number | null): void {
    this.navigate({ categoryId: id });
  }

  pickHashtag(tag: string | null): void {
    this.navigate({ hashtag: tag });
  }

  clearAll(): void {
    this.term.set('');
    this.router.navigate([], { relativeTo: this.route, queryParams: {} });
  }
}
