import { Component, OnInit, inject, signal, computed } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router } from '@angular/router';
import { FeatureFlagsService } from '../../../core/services/feature-flags.service';
import { ChatService } from '../../../core/services/chat.service';
import { Observable, of } from 'rxjs';
import { map } from 'rxjs/operators';
import { DiscoveryService } from '../../../core/services/discovery.service';
import { GeographyService } from '../../../core/services/geography.service';
import { AuthService } from '../../../core/services/auth.service';
import { ToastService } from '../../../core/services/toast.service';
import { DiscoverySearchResult, Division, GeoCountry, JobPreview, BusinessPreview, EventPreview, CommunityPreview, PostPreview, MemberPreview } from '../../../core/models';
import { SelectOption, SearchableSelectComponent } from '../../../shared/components/searchable-select/searchable-select.component';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { ImageErrorHandlerDirective } from '../../../shared/directives/image-error-handler.directive';
import { HighlightPipe } from '../../../shared/pipes/highlight.pipe';
import { TranslatePipe } from '@ngx-translate/core';
import { timeAgo } from '../../../shared/utils/time-ago';
import { ReportService } from '../../../core/services/report.service';
import { ReportModalComponent } from '../../../shared/components/report-modal/report-modal.component';
import { ReportReason } from '../../../core/models';

export type SearchResultType = 'all' | 'jobs' | 'businesses' | 'communities' | 'posts' | 'members';
type SortOrder = 'relevant' | 'latest';

/**
 * Combined, type-labeled search across Jobs/Businesses/Communities/Posts/
 * Members — backed by the widened discovery.service.ts searchAll(), which
 * already applies the Country -> State -> City hierarchy per type (Members
 * excluded for guests server-side, see discovery.service.ts's currentUserId
 * gate). Reached via the navbar search icon added to user-layout.
 */
@Component({
  selector: 'app-search-results',
  standalone: true,
  imports: [CommonModule, FormsModule, SearchableSelectComponent, ImageUrlPipe, ImageErrorHandlerDirective, HighlightPipe, TranslatePipe, ReportModalComponent],
  templateUrl: './search-results.component.html',
  styleUrls: ['./search-results.component.scss'],
})
export class SearchResultsComponent implements OnInit {
  private route = inject(ActivatedRoute);
  private router = inject(Router);
  private chat = inject(ChatService);
  flags = inject(FeatureFlagsService);
  private discoveryService = inject(DiscoveryService);
  private geographyService = inject(GeographyService);
  private toast = inject(ToastService);
  private reportService = inject(ReportService);
  authService = inject(AuthService);

  readonly LIMIT = 20;
  readonly skeletonItems = Array(6);
  readonly timeAgo = timeAgo;

  query        = signal('');
  results      = signal<DiscoverySearchResult | null>(null);
  loading      = signal(false);
  activeFilter = signal<SearchResultType>('all');
  sortOrder    = signal<SortOrder>('relevant');

  // ── Location filter — same Country -> State -> City id-based hierarchy
  // Business/Jobs/Communities all use. ─────────────────────────────────
  filterCountryId = signal<number | null>(null);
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

  readonly sortOptions: SelectOption[] = [
    { value: 'relevant', label: 'user.search.sortRelevant' },
    { value: 'latest',   label: 'user.search.sortLatest' },
  ];

  citySearchFn = (search: string): Observable<SelectOption[]> => {
    const countryId = this.filterCountryId();
    const divisionId = this.filterStateId() ?? undefined;
    if (!countryId) return of([]);
    return this.geographyService.searchCities({
      divisionId,
      countryId: divisionId ? undefined : countryId,
      search, page: 1, limit: 20,
    }).pipe(map(res => res.data.map(c => ({ value: c.id, label: c.name }))));
  };

  /** Human-readable "Country, State" label for the results summary bar —
   * city is deliberately not included here: the remote-search city picker
   * never surfaces the selected city's name back to this component (see
   * SearchableSelectComponent's ControlValueAccessor, value-only). */
  locationLabel = computed<string>(() => {
    const countryId = this.filterCountryId();
    const stateId = this.filterStateId();
    const countryName = countryId ? this.geoCountries().find(c => c.id === countryId)?.name : undefined;
    const stateName = stateId ? this.divisionOptions().find(d => d.id === stateId)?.name : undefined;
    return [stateName, countryName].filter(Boolean).join(', ');
  });

  private sortByCreatedAt<T extends { createdAt: string }>(list: T[]): T[] {
    return this.sortOrder() === 'latest'
      ? [...list].sort((a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime())
      : list;
  }

  jobs        = computed<JobPreview[]>(() => this.sortByCreatedAt(this.results()?.jobs ?? []));
  businesses  = computed<BusinessPreview[]>(() => this.sortByCreatedAt(this.results()?.businesses ?? []));
  communities = computed<CommunityPreview[]>(() => this.results()?.communities ?? []);
  posts       = computed<PostPreview[]>(() => this.sortByCreatedAt(this.results()?.posts ?? []));
  members     = computed<MemberPreview[]>(() => this.results()?.members ?? []);

  totalCount = computed(() =>
    this.jobs().length + this.businesses().length + this.communities().length + this.posts().length + this.members().length,
  );

  filterTabs = computed(() => {
    const tabs: { id: SearchResultType; label: string; icon: string; count: number; color: string }[] = [
      { id: 'all',         label: 'user.search.all',         icon: 'bi-grid-3x3-gap-fill', count: this.totalCount(),        color: '' },
      { id: 'jobs',        label: 'user.search.jobs',        icon: 'bi-briefcase-fill',    count: this.jobs().length,        color: 'job' },
      { id: 'posts',       label: 'user.search.posts',       icon: 'bi-file-post-fill',    count: this.posts().length,       color: 'post' },
      { id: 'communities', label: 'user.search.communities', icon: 'bi-people-fill',       count: this.communities().length, color: 'community' },
      { id: 'businesses',  label: 'user.search.businesses',  icon: 'bi-shop',              count: this.businesses().length,  color: 'business' },
    ];
    if (this.authService.isAuthenticated()) {
      tabs.splice(3, 0, { id: 'members', label: 'user.search.members', icon: 'bi-person-fill', count: this.members().length, color: 'member' });
    }
    return tabs;
  });

  showJobs        = computed(() => this.activeFilter() === 'all' || this.activeFilter() === 'jobs');
  showBusinesses  = computed(() => this.activeFilter() === 'all' || this.activeFilter() === 'businesses');
  showCommunities = computed(() => this.activeFilter() === 'all' || this.activeFilter() === 'communities');
  showPosts       = computed(() => this.activeFilter() === 'all' || this.activeFilter() === 'posts');
  showMembers     = computed(() => this.activeFilter() === 'all' || this.activeFilter() === 'members');

  ngOnInit(): void {
    this.loadGeoCountries();
    this.route.queryParams.subscribe((params) => {
      this.query.set(params['q'] ?? '');
      const countryId = params['countryId'] ? Number(params['countryId']) : null;
      this.filterCountryId.set(countryId);
      this.filterStateId.set(params['stateId'] ? Number(params['stateId']) : null);
      this.filterCityId.set(params['cityId'] ? Number(params['cityId']) : null);
      this.divisionOptions.set([]);
      if (countryId) this.loadDivisions(countryId);
      this.activeFilter.set('all');
      this.runSearch();
    });
  }

  private loadGeoCountries(): void {
    this.geographyService.getCountries().subscribe({
      next: (data) => this.geoCountries.set(data),
      error: () => {},
    });
  }

  private loadDivisions(countryId: number): void {
    this.geographyService.getDivisions(countryId).subscribe({
      next: (list) => this.divisionOptions.set(list),
      error: () => this.divisionOptions.set([]),
    });
  }

  private runSearch(): void {
    const q = this.query().trim();
    if (!q) { this.results.set(null); return; }
    this.loading.set(true);
    this.discoveryService.search(q, this.filterCountryId() ?? undefined, this.LIMIT, this.filterStateId() ?? undefined, this.filterCityId() ?? undefined)
      .subscribe({
        next: (res) => { this.results.set(res); this.loading.set(false); },
        error: () => { this.loading.set(false); },
      });
  }

  /** Re-navigates with updated query params — keeps the URL bookmarkable/shareable. */
  private updateQueryParams(patch: Record<string, unknown>): void {
    this.router.navigate([], {
      relativeTo: this.route,
      queryParams: patch,
      queryParamsHandling: 'merge',
    });
  }

  private searchDebounce: any = null;

  onSearchInput(value: string): void {
    this.query.set(value);
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
    this.searchDebounce = setTimeout(() => this.updateQueryParams({ q: value || null }), 300);
  }

  clearSearch(): void {
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
    this.query.set('');
    this.updateQueryParams({ q: null });
  }

  onFilterCountryChange(value: string | number | null): void {
    this.updateQueryParams({ countryId: value || null, stateId: null, cityId: null });
  }

  onFilterStateChange(value: string | number | null): void {
    this.updateQueryParams({ stateId: value || null, cityId: null });
  }

  onFilterCityChange(value: string | number | null): void {
    this.updateQueryParams({ cityId: value || null });
  }

  resetAll(): void {
    this.updateQueryParams({ countryId: null, stateId: null, cityId: null });
  }

  onSortChange(value: string | number | null): void {
    this.sortOrder.set((value as SortOrder) || 'relevant');
  }

  setFilter(type: SearchResultType): void {
    this.activeFilter.set(type);
  }

  saveSearchAlert(): void {
    this.toast.info('user.search.saveAlertComingSoon');
  }

  messageMember(member: MemberPreview): void {
    this.chat.startConversation(member.id, 'direct').subscribe({
      next: (conv) => this.router.navigate(['/user/messages', conv.id]),
      error: () => this.toast.error('messages.startFailed'),
    });
  }

  viewMemberProfile(member: MemberPreview): void {
    this.router.navigate(['/profile', member.id]);
  }

  reportModalOpen = signal(false);
  reportTargetUserId = signal<string | null>(null);
  reportSubmitting = signal(false);

  reportMember(member: MemberPreview): void {
    this.reportTargetUserId.set(member.id);
    this.reportModalOpen.set(true);
  }

  closeReportModal(): void {
    this.reportModalOpen.set(false);
    this.reportTargetUserId.set(null);
  }

  submitMemberReport(payload: { reason: ReportReason; details?: string }): void {
    const userId = this.reportTargetUserId();
    if (!userId) return;
    this.reportSubmitting.set(true);
    this.reportService.createReport('USER', userId, payload.reason, payload.details).subscribe({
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

  goToJob(id: string): void { this.router.navigate(['/user/jobs', id]); }
  goToBusiness(id: string): void { this.router.navigate(['/user/business', id]); }
  goToCommunity(id: string): void { this.router.navigate(['/user/community', id]); }
  goToPost(post: PostPreview): void {
    if (!post.community?.id) return;
    this.router.navigate(['/user/community', post.community.id], { fragment: `post-${post.id}` });
  }

  getInitials(name: string | undefined | null): string {
    if (!name) return '?';
    return name.trim().split(/\s+/).slice(0, 2).map(p => p.charAt(0).toUpperCase()).join('');
  }

  /** `[city, state, country]` joined, skipping any that are missing — used
   * by every card type that shows a location line. */
  joinLocation(...parts: (string | null | undefined)[]): string {
    return parts.filter((p): p is string => !!p).join(', ');
  }

  jobSalaryLabel(job: JobPreview): string {
    if (job.salaryHidden) return job.jobType ?? '';
    const period = job.salaryType ? ` / ${job.salaryType}` : '';
    if (job.salaryMin != null && job.salaryMax != null) return `${job.salaryMin.toLocaleString()} – ${job.salaryMax.toLocaleString()}${period}`;
    if (job.salaryMin != null) return `${job.salaryMin.toLocaleString()}+${period}`;
    if (job.salaryMax != null) return `${job.salaryMax.toLocaleString()}${period}`;
    return job.jobType ?? '';
  }

  /** Deterministic gradient pair per id — gives Posts/Members visual variety
   * (matching the reference design's mix of rose/purple post avatars)
   * without needing any extra backend data. */
  private readonly gradients = [
    ['#DB2777', '#BE185D'], ['#7C3AED', '#6D28D9'], ['#2563EB', '#1D4ED8'],
    ['#059669', '#047857'], ['#D97706', '#B45309'], ['#DC2626', '#B91C1C'],
  ];
  avatarGradient(id: string): string {
    let hash = 0;
    for (let i = 0; i < id.length; i++) hash = id.charCodeAt(i) + ((hash << 5) - hash);
    const [from, to] = this.gradients[Math.abs(hash) % this.gradients.length];
    return `linear-gradient(135deg, ${from}, ${to})`;
  }
}
