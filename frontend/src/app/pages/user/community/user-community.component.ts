import { Component, OnInit, OnDestroy, ElementRef, HostListener, inject, signal, computed, viewChild, viewChildren, effect } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { Observable, of } from 'rxjs';
import { CommunityService } from '../../../core/services/community.service';
import { PostService } from '../../../core/services/post.service';
import { AuthService } from '../../../core/services/auth.service';
import { ToastService } from '../../../core/services/toast.service';
import { Community, Post, PaginatedResponse, CommunityAnalyticsCounts, GeoCountry, Division, ReportReason } from '../../../core/models';
import { ReportService } from '../../../core/services/report.service';
import { ReportModalComponent } from '../../../shared/components/report-modal/report-modal.component';
import { GeographyService } from '../../../core/services/geography.service';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { ImageErrorHandlerDirective } from '../../../shared/directives/image-error-handler.directive';
import { SelectOption, SearchableSelectComponent } from '../../../shared/components/searchable-select/searchable-select.component';
import { CommunityFormModalComponent } from '../../../shared/components/community-form-modal/community-form-modal.component';
import { CommunityDeleteModalComponent } from '../../../shared/components/community-delete-modal/community-delete-modal.component';
import { CommunityJoinModalComponent } from '../../../shared/components/community-join-modal/community-join-modal.component';
import { CommunityLeaveModalComponent } from '../../../shared/components/community-leave-modal/community-leave-modal.component';
import { ScrollLockDirective } from '../../../shared/directives/scroll-lock.directive';
import { TranslatePipe } from '@ngx-translate/core';
import { getCategoryIcon } from '../../../shared/utils/category-icons';
import { PostVideoComponent } from '../../../shared/components/post-video/post-video.component';
import { LanguageService } from '../../../core/services/language.service';
import { TranslationService } from '../../../core/services/translation.service';
import { InlineSpinnerComponent } from '../../../shared/components/inline-spinner/inline-spinner.component';
import { finalize, map } from 'rxjs/operators';

export type CommunityTab = 'all' | 'joined' | 'trending' | 'pending';
export type CommunityViewMode = 'grid' | 'list';

interface FilterTab {
  id: CommunityTab;
  label: string;
  icon: string;
  badge?: number;
}

@Component({
  selector: 'app-user-community',
  standalone: true,
  imports: [PostVideoComponent, CommonModule, FormsModule, ImageUrlPipe, ImageErrorHandlerDirective, CommunityFormModalComponent, CommunityDeleteModalComponent, CommunityJoinModalComponent, CommunityLeaveModalComponent, ScrollLockDirective, TranslatePipe, SearchableSelectComponent, InlineSpinnerComponent, ReportModalComponent],
  templateUrl: './user-community.component.html',
  styleUrls: ['./user-community.component.scss'],
})
export class UserCommunityComponent implements OnInit, OnDestroy {
  private communityService = inject(CommunityService);
  private postService       = inject(PostService);
  authService               = inject(AuthService);
  private toast             = inject(ToastService);
  private reportService     = inject(ReportService);
  private router            = inject(Router);
  private geographyService  = inject(GeographyService);
  language = inject(LanguageService);
  private translationService = inject(TranslationService);

  // ── Location filter — Country -> State -> City, same id-based hierarchy
  // Business/Jobs use. Available to everyone: a logged-in user is already
  // scoped to their own profile country by default (see
  // communities.service.ts's applyNonAdminVisibilityRestriction), but can
  // narrow further with this; a guest has no default, so this is the only
  // way for them to leave the global-communities-only view.
  filterCountryIds = signal<number[]>([]);
  filterStateId    = signal<number | null>(null);
  filterCityId     = signal<number | null>(null);
  geoCountries     = signal<GeoCountry[]>([]);
  divisionOptions  = signal<Division[]>([]);

  geoCountryOptions = computed<SelectOption[]>(() =>
    this.geoCountries().map(c => ({ value: c.id, label: `${c.flagEmoji ?? ''} ${c.name}`.trim() })),
  );
  divisionSelectOptions = computed<SelectOption[]>(() =>
    this.divisionOptions().map(d => ({ value: d.id, label: d.name })),
  );
  singleSelectedCountryId = computed<number | null>(() =>
    this.filterCountryIds().length === 1 ? this.filterCountryIds()[0] : null,
  );

  // ── Mobile-only Advanced Filters drawer — on small screens the inline
  // .uc-guest-country bar (above) is hidden and this location filter moves
  // behind a toggle instead, same collapsed-into-a-drawer pattern as the
  // Business/Events/Jobs pages' Advanced Filters (scoped to just this one
  // filter group here since Community has no others). ──
  showAdvancedFilters = signal(false);
  activeLocationFilterCount = computed(() =>
    (this.filterCountryIds().length ? 1 : 0) + (this.filterStateId() ? 1 : 0) + (this.filterCityId() ? 1 : 0),
  );

  toggleAdvancedFilters(): void {
    this.showAdvancedFilters.update((v) => !v);
  }

  closeAdvancedFilters(): void {
    this.showAdvancedFilters.set(false);
  }

  // ── Spotlight rail — arrow-button navigation ────────────────
  // A signal-based viewChild query (not @ViewChild) so it re-resolves
  // reactively every time the rail's @if condition flips it in/out of the
  // DOM — e.g. re-entering this page after navigating into a community and
  // back, when a plain one-shot setTimeout()-after-load could race the
  // element not existing yet and leave the arrows stuck hidden.
  private spotlightRailEl = viewChild<ElementRef<HTMLElement>>('spotlightRail');
  canScrollSpotlightLeft  = signal(false);

  protected categoryIcon(name?: string | null): string {
    return getCategoryIcon(name);
  }
  canScrollSpotlightRight = signal(false);
  private spotlightResizeObserver?: ResizeObserver;

  // ── Top tabs — sliding active-pill indicator ────────────────
  private tabButtons = viewChildren<ElementRef<HTMLButtonElement>>('tabBtn');
  tabIndicatorLeft  = signal(0);
  tabIndicatorWidth = signal(0);
  tabIndicatorReady = signal(false);

  // ── Core data signals ──────────────────────────────────────
  communities  = signal<Community[]>([]);
  loading      = signal(true);
  // Gates the full-page loading screen — true only until the very first
  // fetch resolves, then stays true forever after. Every later fetch
  // (tab switch, pagination, search) still flips `loading`, but the page
  // itself (head/tabs/spotlight/results) stays mounted throughout instead
  // of being torn down and rebuilt, which was the "whole page reloads and
  // blinks" symptom — and, as a side effect, was also destroying and
  // recreating the tab buttons on every switch, so the sliding indicator
  // never got a chance to animate.
  pageReady    = signal(false);

  // ── Pagination (backs infinite scroll, not page-number UI) ──
  searchTerm   = signal('');
  currentPage  = signal(1);
  totalPages   = signal(1);
  totalItems   = signal(0);
  pageSize     = signal(10);
  loadingMore  = signal(false);
  hasMore      = computed(() => this.currentPage() < this.totalPages());

  // ── "Back to top" — appears once the user has scrolled down far
  // enough that they'd otherwise have to scroll all the way back up
  // manually (e.g. after infinite-scrolling through several pages). ─
  showScrollTop = signal(false);
  private scrollTicking = false;

  // ── Join / Leave — the confirmation popups live in
  // app-community-join-modal / app-community-leave-modal. ──
  showJoinModal   = signal(false);
  communityToJoin = signal<Community | null>(null);
  showLeaveModal   = signal(false);
  communityToLeave = signal<Community | null>(null);

  // ── Create/Edit/Delete — own communities only; the form lives in
  // app-community-form-modal, the confirm popup in app-community-delete-modal. ──
  showCommunityModal = signal(false);
  editCommunityId    = signal<string | null>(null);
  showDeleteModal    = signal(false);
  communityToDelete  = signal<Community | null>(null);
  /** id of the card whose owner action menu (Edit/Delete) is currently open — only one at a time. */
  openMenuId         = signal<string | null>(null);
  reportModalOpen    = signal(false);
  reportTargetCommunity = signal<Community | null>(null);
  reportSubmitting   = signal(false);

  // ── UI state ───────────────────────────────────────────────
  activeTab = signal<CommunityTab>('all');
  viewMode  = signal<CommunityViewMode>('grid');

  // ── Header stats — platform-wide totals, independent of whichever tab/
  // page happens to be loaded into `communities()` right now, so they never
  // regress to "current page only" the way the old client-side counts did.
  overallStats     = signal<CommunityAnalyticsCounts | null>(null);
  joinedTotalCount = signal(0);
  myPendingCount   = signal(0);

  // ── Filter-tab definitions (segmented control) ──────────────
  pageTabs = computed<FilterTab[]>(() => {
    const tabs: FilterTab[] = [
      { id: 'all',      label: 'user.community.tab.all',      icon: 'bi-grid-3x3-gap', badge: this.overallStats()?.total || undefined },
    ];
    // "Joined" and "Pending Approval" are inherently account-scoped — hidden
    // from guests rather than shown empty/misleading.
    if (this.authService.isAuthenticated()) {
      tabs.push({ id: 'joined', label: 'user.community.tab.joined', icon: 'bi-person-check', badge: this.joinedTotalCount() || undefined });
    }
    tabs.push({ id: 'trending', label: 'user.community.tab.trending', icon: 'bi-lightning-fill' });
    if (this.authService.isAuthenticated()) {
      tabs.push({ id: 'pending', label: 'user.community.tab.pending', icon: 'bi-hourglass-split', badge: this.myPendingCount() || undefined });
    }
    return tabs;
  });

  // ── Joined community ID tracker ───────────────────────────
  joinedCommunityIds = signal<Set<string>>(new Set());

  // ── Computed: communities by tab ───────────────────────────
  // Search and location filters are sent to the backend (see
  // buildCommunitiesParams) — this computed only ever applies the
  // tab-specific client-side adjustment layered on top of whatever page the
  // backend already returned.
  filteredCommunities = computed(() => {
    const tab   = this.activeTab();
    let list    = this.communities();

    // Filter by tab — loadCommunities() already fetches a joined-scoped page
    // when this tab is active, so this filter is normally a no-op; it earns
    // its keep the moment someone leaves a community from within this tab,
    // instantly hiding that card via the optimistic is_joined update instead
    // of waiting on a refetch.
    if (tab === 'joined') {
      list = list.filter((c) => c.is_joined || this.isJoined(c.id));
    } else if (tab === 'trending') {
      // "Trending" = top 12 by member count
      list = [...list].sort(
        (a, b) => (b._count?.members ?? 0) - (a._count?.members ?? 0)
      );
    }

    return list;
  });

  // ── Suggested communities — ranked server-side by country match +
  // interest match + popularity (see CommunityService.getSuggestedCommunities /
  // communities.service.ts getSuggested()). Replaces the old client-side
  // "top 4 by member count" spotlight, which only ever considered whatever
  // page of the general list happened to already be loaded.
  suggestedCommunities = signal<Community[]>([]);

  // ── Popular posts (sidebar) ─────────────────────────────────
  popularPosts  = signal<Post[]>([]);
  postsLoading  = signal(true);

  // ── Popular post image lightbox — same .cd-lightbox used for viewing
  // community post images on the Community Detail / Dashboard pages,
  // replicated here (not the generic ImageViewerComponent) since these are
  // the same Post entities. ──
  lightboxOpen    = signal(false);
  lightboxImages  = signal<string[]>([]);
  activeImageIndex = signal(0);

  // ── Dynamic content translation (Tamil) — community descriptions ──
  isTranslatingDescriptions = signal(false);
  private translatedDescriptions = signal<Map<string, string>>(new Map());

  constructor() {
    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const communities = [...this.filteredCommunities(), ...this.suggestedCommunities()];
      if (!isTamil || communities.length === 0) {
        this.translatedDescriptions.set(new Map());
        return;
      }
      this.translateVisibleDescriptions(communities, version);
    });

    // Re-check the arrows' enabled/disabled state whenever the rail element
    // (re)appears in the DOM — covers first load, re-entering this page
    // after navigating into a community and back (a fresh component
    // instance, so the element mounts again from scratch), and the
    // featured-communities list changing — plus a ResizeObserver on the
    // element itself for plain window/layout resizes.
    effect((onCleanup) => {
      const ref = this.spotlightRailEl();
      this.suggestedCommunities(); // re-run this effect when the card count changes too
      this.spotlightResizeObserver?.disconnect();
      this.spotlightResizeObserver = undefined;

      if (!ref) {
        this.canScrollSpotlightLeft.set(false);
        this.canScrollSpotlightRight.set(false);
        return;
      }

      const el = ref.nativeElement;
      this.updateSpotlightScrollState();
      this.spotlightResizeObserver = new ResizeObserver(() => this.updateSpotlightScrollState());
      this.spotlightResizeObserver.observe(el);

      onCleanup(() => this.spotlightResizeObserver?.disconnect());
    });

    // Slide the active-tab pill under whichever button is active — recomputed
    // whenever the active tab or the tab list itself (labels/badge widths)
    // changes, and once the buttons first mount.
    effect(() => {
      this.tabButtons();
      this.activeTab();
      this.pageTabs();
      this.updateTabIndicator();
    });
  }

  @HostListener('window:resize')
  onWindowResize(): void {
    this.updateTabIndicator();
  }

  @HostListener('window:scroll')
  onWindowScroll(): void {
    if (this.scrollTicking) return;
    this.scrollTicking = true;
    requestAnimationFrame(() => {
      this.showScrollTop.set(window.scrollY > 600);

      // Infinite scroll — fetch the next page once the user is within one
      // screen's height of the bottom of the document.
      const nearBottom = window.innerHeight + window.scrollY >= document.body.scrollHeight - window.innerHeight;
      if (nearBottom && this.pageReady() && this.hasMore() && !this.loading() && !this.loadingMore()) {
        this.loadMoreCommunities();
      }

      this.scrollTicking = false;
    });
  }

  scrollToTop(): void {
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  private translateVisibleDescriptions(communities: Community[], requestVersion: number): void {
    const fields: Record<string, string> = {};
    for (const community of communities) {
      if (community.description) fields[`${community.id}:description`] = community.description;
      if (community.rejectionReason) fields[`${community.id}:reason`] = community.rejectionReason;
    }
    if (Object.keys(fields).length === 0) return;

    this.isTranslatingDescriptions.set(true);
    this.translationService.translateFields(fields, 'ta')
      .pipe(finalize(() => this.isTranslatingDescriptions.set(false)))
      .subscribe((translated) => {
        if (this.language.languageVersion() !== requestVersion) return;
        this.translatedDescriptions.set(new Map(Object.entries(translated)));
      });
  }

  /** Read path templates use instead of `community.description` directly. */
  displayCommunityDescription(community: Community): string | undefined {
    return this.translatedDescriptions().get(`${community.id}:description`) ?? community.description ?? undefined;
  }

  /** Read path templates use instead of `community.rejectionReason` directly. */
  displayCommunityRejectionReason(community: Community): string | undefined {
    return this.translatedDescriptions().get(`${community.id}:reason`) ?? community.rejectionReason ?? undefined;
  }

  private updateTabIndicator(): void {
    const tabs = this.pageTabs();
    const idx = tabs.findIndex(t => t.id === this.activeTab());
    const btn = this.tabButtons()[idx]?.nativeElement;
    if (!btn) return;
    this.tabIndicatorLeft.set(btn.offsetLeft);
    this.tabIndicatorWidth.set(btn.offsetWidth);
    this.tabIndicatorReady.set(true);
  }

  // ──────────────────────────────────────────────────────────
  ngOnInit(): void {
    this.loadCommunities();
    this.loadPopularPosts();
    this.loadOverallStats();
    this.loadGeoCountries();

    // Guests can browse the public directory above, but "suggested for
    // you"/"joined"/"pending" are all account-scoped — nothing to load.
    if (!this.authService.isAuthenticated()) {
      return;
    }

    this.loadSuggestedCommunities();
    this.loadJoinedTotalCount();
    this.loadMyPendingCount();
  }

  private loadGeoCountries(): void {
    this.geographyService.getCountries().subscribe({
      next: (data) => this.geoCountries.set(data),
      error: () => {},
    });
  }

  // ── Location filter (id-based, cascading) — same pattern as Business/Jobs ──
  onFilterCountryIdsChange(ids: (string | number)[]): void {
    const next = ids.map(Number).filter((n) => Number.isInteger(n));
    this.filterCountryIds.set(next);
    this.filterStateId.set(null);
    this.filterCityId.set(null);
    this.divisionOptions.set([]);
    if (next.length === 1) this.loadDivisions(next[0]);
    this.loadCommunities();
  }

  private loadDivisions(countryId: number): void {
    this.geographyService.getDivisions(countryId).subscribe({
      next: (list) => this.divisionOptions.set(list),
      error: () => this.divisionOptions.set([]),
    });
  }

  onFilterStateChange(value: string | number | null): void {
    this.filterStateId.set(value ? Number(value) : null);
    this.filterCityId.set(null);
    this.loadCommunities();
  }

  onFilterCityChange(value: string | number | null): void {
    this.filterCityId.set(value ? Number(value) : null);
    this.loadCommunities();
  }

  /** Remote city search, scoped to the selected state or country. */
  citySearchFn = (query: string): Observable<SelectOption[]> => {
    const countryId = this.singleSelectedCountryId();
    const divisionId = this.filterStateId() ?? undefined;
    if (!countryId) return of([]);
    return this.geographyService.searchCities({
      divisionId,
      countryId: divisionId ? undefined : countryId,
      search: query, page: 1, limit: 20,
    }).pipe(map((res) => res.data.map((c) => ({ value: c.id, label: c.name }))));
  };

  /** Country + interests + popularity ranked list — see suggestedCommunities above. */
  loadSuggestedCommunities(): void {
    this.communityService.getSuggestedCommunities(8).subscribe({
      next: (communities) => this.suggestedCommunities.set(communities),
      error: () => {},
    });
  }

  ngOnDestroy(): void {
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
    this.spotlightResizeObserver?.disconnect();
  }

  // ── Load communities ───────────────────────────────────────
  // The "Joined" tab fetches its own joined-scoped page from the backend
  // (not a client-side filter of whatever page of the general list happens
  // to be loaded) — otherwise a user with joined communities beyond page 1
  // of the "All" list would never see most of them under "Joined".
  private buildCommunitiesParams(page: number): Record<string, any> {
    const params: Record<string, any> = {
      user_id: this.authService.currentUser()?.id ?? '',
      page,
      limit: this.pageSize(),
    };
    if (this.activeTab() === 'joined') params['joined'] = true;
    if (this.searchTerm().trim()) params['search'] = this.searchTerm().trim();
    if (this.filterCountryIds().length) params['countryIds'] = this.filterCountryIds().join(',');
    if (this.filterStateId()) params['stateId'] = this.filterStateId();
    if (this.filterCityId()) params['cityId'] = this.filterCityId();
    return params;
  }

  /** "Pending Approval" tab — the caller's own communities still awaiting admin
   * action: freshly submitted (PENDING) or kicked back for more info (NEEDS_INFO). */
  private fetchCommunitiesForCurrentTab(page: number) {
    if (this.activeTab() === 'pending') {
      return this.communityService.getMyCreatedCommunities({ page, limit: this.pageSize(), approvalStatus: ['PENDING', 'NEEDS_INFO'] });
    }
    return this.communityService.getCommunities(this.buildCommunitiesParams(page));
  }

  /** Fresh page-1 fetch — replaces whatever's currently loaded (tab switch, initial load). */
  loadCommunities(): void {
    this.loading.set(true);
    this.currentPage.set(1);

    this.fetchCommunitiesForCurrentTab(1).subscribe({
      next: (response: PaginatedResponse<Community>) => {
        this.communities.set(response.data);
        this.totalPages.set(response.totalPages);
        this.totalItems.set(response.total);
        this.updateJoinedStatus(response.data);
        this.loading.set(false);
        this.pageReady.set(true);
      },
      error: () => {
        this.toast.error('user.community.toast.failedLoadCommunities');
        this.loading.set(false);
        this.pageReady.set(true);
      },
    });
  }

  /** Infinite scroll — fetches the next page and appends it to what's already loaded. */
  loadMoreCommunities(): void {
    if (!this.hasMore() || this.loading() || this.loadingMore()) return;
    const nextPage = this.currentPage() + 1;
    this.loadingMore.set(true);

    this.fetchCommunitiesForCurrentTab(nextPage).subscribe({
      next: (response: PaginatedResponse<Community>) => {
        this.communities.update(list => [...list, ...response.data]);
        this.currentPage.set(nextPage);
        this.totalPages.set(response.totalPages);
        this.totalItems.set(response.total);
        this.updateJoinedStatus(response.data);
        this.loadingMore.set(false);
      },
      error: () => {
        this.toast.error('user.community.toast.failedLoadMoreCommunities');
        this.loadingMore.set(false);
      },
    });
  }

  // ── Header stats — the true platform-wide totals (not just whatever
  // page/tab is currently loaded into `communities()`). ───────
  loadOverallStats(): void {
    this.communityService.getCommunityAnalytics().subscribe({
      next: (stats) => this.overallStats.set(stats),
      error: () => {},
    });
  }

  loadJoinedTotalCount(): void {
    this.communityService.getCommunities({ joined: true, page: 1, limit: 1 }).subscribe({
      next: (response: PaginatedResponse<Community>) => this.joinedTotalCount.set(response.total),
      error: () => {},
    });
  }

  loadMyPendingCount(): void {
    this.communityService.getMyCreatedCommunities({ page: 1, limit: 1, approvalStatus: ['PENDING', 'NEEDS_INFO'] }).subscribe({
      next: (response: PaginatedResponse<Community>) => this.myPendingCount.set(response.total),
      error: () => {},
    });
  }

  // ── Load popular posts (sidebar) ───────────────────────────
  // Fetches recent posts and ranks them client-side by engagement (likes +
  // comments), using real _count fields rather than a dedicated "popular"
  // endpoint (unlike suggestedCommunities above, which is server-ranked). On the
  // "Joined" tab this is scoped to only the caller's joined communities
  // (via the same `joined` filter used for the communities list itself),
  // so the sidebar never shows posts from communities they haven't joined
  // while browsing their own communities.
  loadPopularPosts(): void {
    this.postsLoading.set(true);
    const params: Record<string, any> = { limit: 20 };
    if (this.activeTab() === 'joined') params['joined'] = true;

    this.postService.getPosts(undefined, params).subscribe({
      next: (response: PaginatedResponse<Post>) => {
        const ranked = [...response.data].sort((a, b) => {
          const scoreA = (a._count?.likes ?? 0) + (a._count?.comments ?? 0);
          const scoreB = (b._count?.likes ?? 0) + (b._count?.comments ?? 0);
          return scoreB - scoreA;
        });
        this.popularPosts.set(ranked.slice(0, 3));
        this.postsLoading.set(false);
      },
      error: () => {
        this.postsLoading.set(false);
      },
    });
  }

  // ── Joined status helpers ──────────────────────────────────
  // Merges rather than replaces — loadMoreCommunities() calls this with just
  // the newly-appended page, and replacing the whole set from that alone
  // would wipe out what earlier pages had already recorded.
  private updateJoinedStatus(communities: Community[]): void {
    this.joinedCommunityIds.update((ids) => {
      const next = new Set(ids);
      communities.forEach((c) => {
        if (c.is_joined) next.add(c.id);
        else next.delete(c.id);
      });
      return next;
    });
  }

  isJoined(communityId: string): boolean {
    return this.joinedCommunityIds().has(communityId);
  }

  // ── Tab navigation ─────────────────────────────────────────
  setTab(tab: CommunityTab): void {
    if (this.activeTab() === tab) return;
    this.activeTab.set(tab);
    this.searchTerm.set('');
    // "Joined" is a differently-scoped server fetch than "All"/"Trending"
    // (see loadCommunities), so switching tabs needs a fresh page-1 fetch,
    // not just a re-filter of whatever's already loaded — loadCommunities()
    // resets currentPage itself.
    this.loadCommunities();
    // Popular posts is scoped the same way (see loadPopularPosts) — re-fetch
    // so switching to "Joined" narrows it to the caller's own communities
    // instead of leaving the previous tab's posts showing.
    this.loadPopularPosts();
  }

  setViewMode(mode: CommunityViewMode): void {
    this.viewMode.set(mode);
  }

  // ── Search — backend-driven (communities.service.ts's own name/description
  // ILIKE), debounced the same way Jobs' search box is. ─────────────────
  private searchDebounce: any = null;

  onSearch(event: Event): void {
    const value = (event.target as HTMLInputElement).value;
    this.searchTerm.set(value);
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
    this.searchDebounce = setTimeout(() => this.loadCommunities(), 300);
  }

  clearSearch(): void {
    this.searchTerm.set('');
    this.loadCommunities();
  }

  // ── Community actions ──────────────────────────────────────
  openJoinModal(event: Event, community: Community): void {
    event.stopPropagation();
    if (!this.authService.isAuthenticated()) {
      this.router.navigate(['/auth/register'], { queryParams: { returnUrl: this.router.url } });
      return;
    }
    this.communityToJoin.set(community);
    this.showJoinModal.set(true);
  }

  closeJoinModal(): void {
    this.showJoinModal.set(false);
    this.communityToJoin.set(null);
  }

  onCommunityJoined(communityId: string): void {
    // Optimistically patch is_joined on the local object
    this.communities.update(list =>
      list.map(c => c.id === communityId ? { ...c, is_joined: true } : c)
    );
    this.joinedCommunityIds.update((ids) => {
      const n = new Set(ids);
      n.add(communityId);
      return n;
    });
    this.joinedTotalCount.update(n => n + 1);
  }

  openLeaveModal(event: Event, community: Community): void {
    event.stopPropagation();
    this.communityToLeave.set(community);
    this.showLeaveModal.set(true);
  }

  closeLeaveModal(): void {
    this.showLeaveModal.set(false);
    this.communityToLeave.set(null);
  }

  onCommunityLeft(communityId: string): void {
    // Optimistically patch is_joined on the local object so UI updates instantly
    this.communities.update(list =>
      list.map(c => c.id === communityId ? { ...c, is_joined: false } : c)
    );
    this.joinedCommunityIds.update((ids) => {
      const n = new Set(ids);
      n.delete(communityId);
      return n;
    });
    this.joinedTotalCount.update(n => Math.max(0, n - 1));
  }

  // ── Navigation ─────────────────────────────────────────────
  navigateToCommunity(communityId: string): void {
    this.router.navigate(['/user/community', communityId]);
  }

  // ── Popular post image lightbox ─────────────────────────────
  openImagePreview(event: Event, images: string[], startIndex = 0): void {
    event.stopPropagation();
    if (!images?.length) return;
    this.lightboxImages.set(images);
    this.activeImageIndex.set(Math.max(0, Math.min(startIndex, images.length - 1)));
    this.lightboxOpen.set(true);
  }

  closeImagePreview(): void {
    this.lightboxOpen.set(false);
    this.lightboxImages.set([]);
    this.activeImageIndex.set(0);
  }

  nextPreviewImage(): void {
    const images = this.lightboxImages();
    if (!images.length) return;
    this.activeImageIndex.update((current) => (current + 1) % images.length);
  }

  prevPreviewImage(): void {
    const images = this.lightboxImages();
    if (!images.length) return;
    this.activeImageIndex.update((current) => (current - 1 + images.length) % images.length);
  }

  getActivePreviewImage(): string | null {
    const images = this.lightboxImages();
    const index = this.activeImageIndex();
    if (!images.length || index < 0 || index >= images.length) return null;
    return images[index] ?? null;
  }

  @HostListener('document:keydown.escape', ['$event'])
  onLightboxEscapeKey(event: KeyboardEvent): void {
    if (!this.lightboxOpen()) return;
    event.preventDefault();
    this.closeImagePreview();
  }

  @HostListener('document:keydown.arrowright', ['$event'])
  onLightboxArrowRightKey(event: KeyboardEvent): void {
    if (!this.lightboxOpen()) return;
    event.preventDefault();
    this.nextPreviewImage();
  }

  @HostListener('document:keydown.arrowleft', ['$event'])
  onLightboxArrowLeftKey(event: KeyboardEvent): void {
    if (!this.lightboxOpen()) return;
    event.preventDefault();
    this.prevPreviewImage();
  }

  // ── Initials for avatar tiles (used when no cover image) ──
  getInitials(name: string): string {
    const parts = name.trim().split(/\s+/).slice(0, 2);
    const initials = parts.map((p) => p.charAt(0).toUpperCase()).join('');
    return initials || '?';
  }

  // ── Avatar/cover gradient placeholder (based on name hash) ─
  getCoverGradient(name: string): string {
    const gradients = [
      'linear-gradient(135deg, #F59E0B 0%, #D97706 100%)',
      'linear-gradient(135deg, #1C1917 0%, #44403C 100%)',
      'linear-gradient(135deg, #0EA5E9 0%, #0284C7 100%)',
      'linear-gradient(135deg, #16A34A 0%, #15803D 100%)',
      'linear-gradient(135deg, #7C3AED 0%, #6D28D9 100%)',
      'linear-gradient(135deg, #DC2626 0%, #B91C1C 100%)',
      'linear-gradient(135deg, #D97706 0%, #B45309 100%)',
      'linear-gradient(135deg, #0D9488 0%, #0F766E 100%)',
    ];
    let hash = 0;
    for (let i = 0; i < name.length; i++) {
      hash = (hash * 31 + name.charCodeAt(i)) & 0xffff;
    }
    return gradients[hash % gradients.length];
  }

  // ── Spotlight rail navigation — arrow buttons instead of relying on
  // drag/trackpad scrolling; still backed by native scrollLeft so touch
  // gestures keep working too. ──
  scrollSpotlight(direction: 'left' | 'right'): void {
    const el = this.spotlightRailEl()?.nativeElement;
    if (!el) return;
    const amount = Math.min(el.clientWidth * 0.9, 760);
    el.scrollBy({ left: direction === 'left' ? -amount : amount, behavior: 'smooth' });
  }

  onSpotlightScroll(): void {
    this.updateSpotlightScrollState();
  }

  private updateSpotlightScrollState(): void {
    const el = this.spotlightRailEl()?.nativeElement;
    if (!el) {
      this.canScrollSpotlightLeft.set(false);
      this.canScrollSpotlightRight.set(false);
      return;
    }
    this.canScrollSpotlightLeft.set(el.scrollLeft > 4);
    this.canScrollSpotlightRight.set(el.scrollLeft + el.clientWidth < el.scrollWidth - 4);
  }

  // ── Ownership + Add/Edit Community modal ────────────────────
  isOwner(community: Community): boolean {
    return !!this.authService.currentUser() && this.authService.currentUser()?.id === community.createdById;
  }

  // Guests see the full form too — app-community-form-modal redirects them
  // to registration only when they actually try to submit.
  openAddCommunity(): void {
    this.editCommunityId.set(null);
    this.showCommunityModal.set(true);
  }

  openEditCommunity(community: Community): void {
    this.editCommunityId.set(community.id);
    this.showCommunityModal.set(true);
  }

  closeCommunityModal(): void {
    this.showCommunityModal.set(false);
    this.editCommunityId.set(null);
  }

  onCommunitySaved(community: Community): void {
    if (community.status === 'PENDING') {
      // Not visible in the public list until approved — only reflect it
      // locally when the user is already looking at their Pending Approval
      // tab; refresh the badge count either way.
      this.loadMyPendingCount();
      if (this.activeTab() !== 'pending') return;
    }
    const exists = this.communities().some(c => c.id === community.id);
    this.communities.update(list =>
      exists ? list.map(c => c.id === community.id ? community : c) : [community, ...list]
    );
  }

  // ── Delete Community ─────────────────────────────────────────
  openDeleteCommunity(community: Community): void {
    this.communityToDelete.set(community);
    this.showDeleteModal.set(true);
  }

  closeDeleteModal(): void {
    this.showDeleteModal.set(false);
    this.communityToDelete.set(null);
  }

  onCommunityDeleted(id: string): void {
    this.communities.update(list => list.filter(c => c.id !== id));
  }

  // ── Card owner action menu (Edit/Delete, behind a three-dot trigger) ──
  toggleActionMenu(event: Event, id: string): void {
    event.stopPropagation();
    this.openMenuId.update(cur => cur === id ? null : id);
  }

  onEditFromMenu(community: Community): void {
    this.openMenuId.set(null);
    this.openEditCommunity(community);
  }

  onDeleteFromMenu(community: Community): void {
    this.openMenuId.set(null);
    this.openDeleteCommunity(community);
  }

  @HostListener('document:click')
  closeActionMenu(): void {
    this.openMenuId.set(null);
  }

  reportCommunity(community: Community, event: Event): void {
    event.stopPropagation();
    this.openMenuId.set(null);
    this.reportTargetCommunity.set(community);
    this.reportModalOpen.set(true);
  }

  closeReportModal(): void {
    this.reportModalOpen.set(false);
    this.reportTargetCommunity.set(null);
  }

  submitCommunityReport(payload: { reason: ReportReason; details?: string }): void {
    const community = this.reportTargetCommunity();
    if (!community) return;
    this.reportSubmitting.set(true);
    this.reportService.createReport('COMMUNITY', community.id, payload.reason, payload.details).subscribe({
      next: () => {
        this.toast.success('shared.report.toastSubmitted');
        this.reportSubmitting.set(false);
        this.closeReportModal();
      },
      error: () => {
        this.toast.error('shared.report.toastFailed');
        this.reportSubmitting.set(false);
      },
    });
  }
}
