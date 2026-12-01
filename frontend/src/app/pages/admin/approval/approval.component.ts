import { Component, DestroyRef, OnInit, HostListener, inject, signal, computed, effect } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { merge } from 'rxjs';
import { CommunityRealtimeService } from '../../../core/services/community-realtime.service';
import { CommonModule, DatePipe } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute } from '@angular/router';
import { Observable, forkJoin, EMPTY } from 'rxjs';
import { finalize, map, tap } from 'rxjs/operators';
import { LanguageService } from '../../../core/services/language.service';
import { TranslationService } from '../../../core/services/translation.service';
import { InlineSpinnerComponent } from '../../../shared/components/inline-spinner/inline-spinner.component';
import { CommunityService, PendingCommunitiesQueryParams } from '../../../core/services/community.service';
import { BusinessService, PendingBusinessQueryParams } from '../../../core/services/business.service';
import { JobService, PendingJobsQueryParams } from '../../../core/services/job.service';
import { EventService, PendingEventsQueryParams } from '../../../core/services/event.service';
import { PostService } from '../../../core/services/post.service';
import { StudentConnectService, VerificationQueueQueryParams } from '../../../core/services/student-connect.service';
import { AuthService } from '../../../core/services/auth.service';
import { ToastService } from '../../../core/services/toast.service';
import { Country, OpeningHoursJson, PaginatedResponse } from '../../../core/models';
import { DAY_LABEL_KEYS, formatDayRange, selectedDayKeys } from '../../../shared/utils/opening-hours';
import { SelectOption, SearchableSelectComponent } from '../../../shared/components/searchable-select/searchable-select.component';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { ImageErrorHandlerDirective } from '../../../shared/directives/image-error-handler.directive';
import { ScrollLockDirective } from '../../../shared/directives/scroll-lock.directive';
import { PendingPostsQueryParams } from '../../../core/services/post.service';
import { DateInputComponent } from '../../../shared/components/date-input/date-input.component';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { PostVideoComponent } from '../../../shared/components/post-video/post-video.component';
import { QrCodeComponent } from '../../../shared/components/qr-code/qr-code.component';
import { LayoutService } from '../../../core/services/layout.service';

export type EntityKey = 'posts' | 'community' | 'business' | 'jobs' | 'events' | 'students';

export interface PendingItem {
  id: string;
  [key: string]: any;
}

interface EntityTab {
  id: EntityKey;
  label: string;
  singular: string;
  icon: string;
}

// 'posts' shares the exact same generic table/filters/actions as the other
// four tabs — one shared table+grid view (see viewMode below) for all of
// them, no per-entity stats cards.
// Remembers the last selected view mode (table/grid) across navigations.
const VIEW_STORAGE_KEY = 'admin-approval:viewMode';

const ENTITY_TABS: EntityTab[] = [
  { id: 'posts',      label: 'admin.approval.label.posts',      singular: 'admin.approval.label.post',      icon: 'bi-file-earmark-text' },
  { id: 'community',  label: 'admin.approval.label.community',  singular: 'admin.approval.label.community', icon: 'bi-people' },
  { id: 'business',   label: 'admin.approval.label.business',   singular: 'admin.approval.label.business',  icon: 'bi-shop' },
  { id: 'jobs',        label: 'admin.approval.label.jobs',       singular: 'admin.approval.label.job',       icon: 'bi-briefcase' },
  { id: 'events',      label: 'admin.approval.label.events',     singular: 'admin.approval.label.event',     icon: 'bi-calendar-event' },
  { id: 'students',    label: 'admin.approval.label.students',   singular: 'admin.approval.label.student',   icon: 'bi-mortarboard' },
];

@Component({
  selector: 'app-approval',
  standalone: true,
  imports: [PostVideoComponent, DateInputComponent, CommonModule, DatePipe, FormsModule, SearchableSelectComponent, ImageUrlPipe, ImageErrorHandlerDirective, ScrollLockDirective, QrCodeComponent, TranslatePipe, InlineSpinnerComponent],
  templateUrl: './approval.component.html',
  styleUrls: ['./approval.component.scss'],
})
export class ApprovalComponent implements OnInit {
  private communityService = inject(CommunityService);
  private businessService  = inject(BusinessService);
  private jobService        = inject(JobService);
  private eventService      = inject(EventService);
  private postService       = inject(PostService);
  private studentConnectService = inject(StudentConnectService);
  private authService       = inject(AuthService);
  private toast             = inject(ToastService);
  private translate         = inject(TranslateService);
  private route              = inject(ActivatedRoute);
  language = inject(LanguageService);
  private translationService = inject(TranslationService);
  private layoutService      = inject(LayoutService);
  private realtime           = inject(CommunityRealtimeService);
  private destroyRef         = inject(DestroyRef);
  private liveRefreshTimer: ReturnType<typeof setTimeout> | null = null;

  readonly entityTabs = ENTITY_TABS;
  activeEntity = signal<EntityKey>('posts');
  /** Students tab has two queues: profile verification and Student Mentor applications. */
  studentQueue = signal<'student' | 'mentor'>('student');
  studentSubCounts = signal({ student: 0, mentor: 0 });

  pendingCounts = signal<Record<EntityKey, number>>({ posts: 0, community: 0, business: 0, jobs: 0, events: 0, students: 0 });

  // Data
  items   = signal<PendingItem[]>([]);
  loading = signal(true);

  // Filters
  filterSearch   = signal('');
  filterCountry  = signal('');
  filterDateFrom = signal('');
  filterDateTo   = signal('');
  filterCountryOptions: SelectOption[] = [];
  private searchDebounce: any = null;

  // Community-only filters — Visibility and Default are meaningless for the
  // other four entity tabs, so the controls only render (and only get sent
  // to the API) while activeEntity() === 'community'.
  filterVisibility = signal<'global' | 'private' | ''>('');
  filterIsDefault  = signal<'true' | 'false' | ''>('');
  readonly visibilityFilterOptions: SelectOption[] = [
    { value: '',        label: 'admin.approval.allVisibility' },
    { value: 'global',  label: 'admin.approval.global' },
    { value: 'private', label: 'admin.approval.private' },
  ];
  readonly defaultFilterOptions: SelectOption[] = [
    { value: '',      label: 'admin.approval.allDefault' },
    { value: 'true',  label: 'admin.approval.defaultOnly' },
    { value: 'false', label: 'admin.approval.nonDefault' },
  ];

  // Business-only filter — a category an admin flagged Critical (see Admin
  // Business → category form). Critical submissions are always listed first
  // and highlighted; this narrows the list to (or away from) them.
  filterCritical = signal<'true' | 'false' | ''>('');
  readonly criticalFilterOptions: SelectOption[] = [
    { value: '',      label: 'admin.approval.allPriorities' },
    { value: 'true',  label: 'admin.approval.criticalOnly' },
    { value: 'false', label: 'admin.approval.nonCritical' },
  ];
  /** Pending businesses in a critical category — drives the Business tab's red badge. */
  criticalPendingCount = signal(0);

  hasActiveFilters = computed(() =>
    !!(this.filterSearch() || this.filterCountry() || this.filterDateFrom() || this.filterDateTo()
      || this.filterVisibility() || this.filterIsDefault() || this.filterCritical())
  );

  // Pagination
  readonly pageSizeOptions: SelectOption[] = [
    { value: 20,  label: '20' },
    { value: 50,  label: '50' },
    { value: 100, label: '100' },
  ];
  pageSize    = signal(20);
  currentPage = signal(1);
  totalPages  = signal(1);
  totalItems  = signal(0);

  showingFrom = computed(() => this.totalItems() === 0 ? 0 : (this.currentPage() - 1) * this.pageSize() + 1);
  showingTo   = computed(() => Math.min(this.currentPage() * this.pageSize(), this.totalItems()));

  // Sort — clickable column headers, same interaction as the Community admin table.
  // Every column is sortable except Actions: 'name' = Item, 'submitter' = Submitted By,
  // 'meta' = Country/Community, 'joined' = Submitted.
  sortBy  = signal<'joined' | 'name' | 'submitter' | 'meta'>('joined');
  sortDir = signal<'asc' | 'desc'>('desc');

  // Selection
  selectedIds   = signal<Set<string>>(new Set());
  selectAll     = signal(false);
  selectedCount = computed(() => this.selectedIds().size);

  // Action state
  approvingId     = signal<string | null>(null);
  rejectingId     = signal<string | null>(null);
  requestingInfoId = signal<string | null>(null);
  bulkProcessing  = signal(false);

  confirmApproveTarget = signal<PendingItem | null>(null);
  confirmRejectTarget  = signal<PendingItem | null>(null);
  confirmMoreInfoTarget = signal<PendingItem | null>(null);
  confirmBulkApprove   = signal(false);
  confirmBulkReject    = signal(false);
  confirmBulkMoreInfo   = signal(false);
  rejectReason          = signal('');
  moreInfoReason         = signal('');

  viewingItem    = signal<PendingItem | null>(null);
  lightboxOpen   = signal(false);
  lightboxImages = signal<string[]>([]);
  activeImageIndex = signal(0);

  // ── View mode (table / grid) ────────────────────────────────────────────
  viewMode = signal<'table' | 'grid'>('table');
  setViewMode(mode: 'table' | 'grid'): void {
    this.viewMode.set(mode);
    sessionStorage.setItem(VIEW_STORAGE_KEY, mode);
  }
  /** Resume the last selected table/grid view across navigations. Absent a
   * saved choice, mobile visitors start on the card grid instead of the
   * wide table. */
  private restoreSavedViewMode(): void {
    const saved = sessionStorage.getItem(VIEW_STORAGE_KEY);
    if (saved === 'table' || saved === 'grid') {
      this.viewMode.set(saved);
    } else if (this.layoutService.isMobile()) {
      this.viewMode.set('grid');
    }
  }

  // Floating header action (shows once scrolled past the page header)
  showHeaderFab = signal(false);
  private scrollTicking = false;

  @HostListener('window:scroll')
  onWindowScroll(): void {
    if (this.scrollTicking) return;
    this.scrollTicking = true;
    requestAnimationFrame(() => {
      this.showHeaderFab.set(window.scrollY >= 120);
      this.scrollTicking = false;
    });
  }

  // ── Dynamic content translation (Tamil) ──────────────────────
  // Names ("name"/"title" of a community/business/job/event) are proper
  // nouns and stay untranslated, except for jobs/events where "title" is a
  // headline rather than a name — same rule this app applies elsewhere.
  isTranslatingItems = signal(false);
  private translatedItemFields = signal<Map<string, string>>(new Map());

  constructor() {
    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const items = this.items();
      const entity = this.activeEntity();
      if (!isTamil || items.length === 0) {
        this.translatedItemFields.set(new Map());
        return;
      }

      const fields: Record<string, string> = {};
      for (const item of items) {
        if (entity === 'posts') {
          const content = item['content'] as string | undefined;
          if (content) fields[`${item.id}:content`] = content;
        } else if (entity === 'students') {
          const intro = item['shortIntro'] as string | undefined;
          if (intro) fields[`${item.id}:description`] = intro;
        } else {
          const description = item['description'] as string | undefined;
          if (description) fields[`${item.id}:description`] = description;
          if (entity === 'jobs' || entity === 'events') {
            const title = item['title'] as string | undefined;
            if (title) fields[`${item.id}:title`] = title;
          }
          if (entity === 'community') {
            const rules = item['rules'] as string[] | undefined;
            if (Array.isArray(rules) && rules.length) fields[`${item.id}:rules`] = this.numberRules(rules);
          }
        }
        const rejectionReason = item['rejectionReason'] as string | undefined;
        if (rejectionReason) fields[`${item.id}:rejectionReason`] = rejectionReason;
      }
      if (Object.keys(fields).length === 0) return;

      this.isTranslatingItems.set(true);
      this.translationService.translateFields(fields, 'ta')
        .pipe(finalize(() => this.isTranslatingItems.set(false)))
        .subscribe((translated) => {
          if (this.language.languageVersion() !== version) return;
          this.translatedItemFields.set(new Map(Object.entries(translated)));
        });
    });
  }

  /** Read path templates use instead of `itemName()`'s raw computation. */
  displayItemName(item: PendingItem): string {
    const entity = this.activeEntity();
    if (entity === 'students') return this.itemName(item);
    if (entity === 'posts') {
      const content = (this.translatedItemFields().get(`${item.id}:content`) ?? (item['content'] as string | undefined))?.trim();
      if (!content) return `${item['type'] ?? 'General'} post`;
      return content.length > 60 ? content.slice(0, 60) + '…' : content;
    }
    if (entity === 'jobs' || entity === 'events') {
      return this.translatedItemFields().get(`${item.id}:title`) ?? item['title'] ?? item['name'] ?? '—';
    }
    return this.itemName(item);
  }

  /** Read path templates use instead of `itemDescription()`'s raw field. */
  displayItemDescription(item: PendingItem): string {
    if (this.activeEntity() === 'posts') {
      return this.translatedItemFields().get(`${item.id}:content`) ?? (item['content'] ?? '');
    }
    if (this.activeEntity() === 'students') {
      return this.translatedItemFields().get(`${item.id}:description`) ?? (item['shortIntro'] ?? '');
    }
    return this.translatedItemFields().get(`${item.id}:description`) ?? (item['description'] ?? '');
  }

  /** Read path templates use instead of `item['rejectionReason']` directly. */
  displayRejectionReason(item: PendingItem): string | undefined {
    return this.translatedItemFields().get(`${item.id}:rejectionReason`) ?? item['rejectionReason'] ?? undefined;
  }

  /** Read path for the community "Rules" detail-section field. */
  private displayRules(item: PendingItem): string {
    const rules = item['rules'] as string[] | undefined;
    if (!Array.isArray(rules) || rules.length === 0) return '—';
    return this.translatedItemFields().get(`${item.id}:rules`) ?? this.numberRules(rules);
  }

  /** "1. …\n2. …" — one rule per line, each keeping its own line breaks (rendered with white-space: pre-line). */
  private numberRules(rules: string[]): string {
    return rules.map((r, i) => `${i + 1}. ${r}`).join('\n');
  }

  ngOnInit(): void {
    this.restoreSavedViewMode();
    const requestedTab = this.route.snapshot.queryParamMap.get('tab') as EntityKey | null;
    if (requestedTab && this.entityTabs.some(t => t.id === requestedTab)) {
      this.activeEntity.set(requestedTab);
    }
    this.loadCountries();
    this.loadPending();
    this.loadAllPendingCounts();
    this.listenForLivePosts();

    // Handles a `?tab=` navigation to this SAME route while this component
    // is already mounted — Angular Router reuses the existing instance for
    // a query-param-only navigation, so ngOnInit itself never re-fires and
    // the snapshot read above only ever reflects the very first load. This
    // is exactly what happens clicking an Events "Pending Approval" link
    // while already on this page showing a different tab: without this,
    // the tab silently stayed on whatever was already active. The
    // subscription's own first (redundant) emission — the same value
    // already handled above — is a no-op via switchEntity()'s existing
    // "already this tab" guard.
    this.route.queryParamMap.subscribe((params) => {
      const tab = params.get('tab') as EntityKey | null;
      if (tab && this.entityTabs.some(t => t.id === tab)) {
        this.switchEntity(tab);
      }
    });
  }

  /** New pending posts / status changes by other admins arrive live (Socket.IO /community, admins room). */
  private listenForLivePosts(): void {
    merge(this.realtime.postPending$, this.realtime.postStatus$)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe(() => {
        if (this.liveRefreshTimer) clearTimeout(this.liveRefreshTimer);
        // Debounced: a burst of events (bulk approve) causes a single refresh.
        this.liveRefreshTimer = setTimeout(() => {
          this.liveRefreshTimer = null;
          this.loadAllPendingCounts();
          // Don't yank the list away while the admin has rows selected for a bulk action.
          if (this.activeEntity() === 'posts' && this.selectedIds().size === 0 && !this.loading()) this.loadPending();
        }, 800);
      });
    this.destroyRef.onDestroy(() => { if (this.liveRefreshTimer) clearTimeout(this.liveRefreshTimer); });
  }

  loadCountries(): void {
    this.authService.getCountries().subscribe({
      next: (res: any) => { this.filterCountryOptions = res.data.map((c: Country) => ({ value: c.name, label: c.name })); },
      error: () => {},
    });
  }

  // ── Entity tab switching ────────────────────────────────────
  switchEntity(key: EntityKey): void {
    if (this.activeEntity() === key) return;
    this.activeEntity.set(key);
    this.currentPage.set(1);
    this.filterSearch.set('');
    this.filterCountry.set('');
    this.filterDateFrom.set('');
    this.filterDateTo.set('');
    this.filterVisibility.set('');
    this.filterIsDefault.set('');
    this.filterCritical.set('');
    this.sortBy.set('joined');
    this.sortDir.set('desc');
    this.loadPending();
  }

  /** Business in an admin-flagged critical category — prioritised and highlighted. */
  isCriticalItem(item: PendingItem): boolean {
    return this.activeEntity() === 'business' && (item['isCritical'] === true || item['category']?.isCritical === true);
  }

  currentTab(): EntityTab {
    return this.entityTabs.find(t => t.id === this.activeEntity())!;
  }

  /** Translated entity nouns for toast interpolation. The tab's `label`/`singular`
   * are catalog keys, so they must be resolved before being placed inside a
   * sentence — otherwise the raw key leaks into the toast. */
  private tabLabel(): string { return (this.translate.instant(this.currentTab().label) as string).toLowerCase(); }
  private tabSingular(): string { return this.translate.instant(this.currentTab().singular) as string; }

  // ── Per-entity service dispatch ─────────────────────────────
  private fetchPending(params: Record<string, any>): Observable<PaginatedResponse<PendingItem>> {
    switch (this.activeEntity()) {
      case 'posts':      return this.postService.getPendingPosts(params as PendingPostsQueryParams) as Observable<PaginatedResponse<PendingItem>>;
      case 'community':  return this.communityService.getPendingCommunities(params as PendingCommunitiesQueryParams) as Observable<PaginatedResponse<PendingItem>>;
      case 'business':   return this.businessService.getPendingBusinesses(params as PendingBusinessQueryParams) as Observable<PaginatedResponse<PendingItem>>;
      case 'jobs':        return this.jobService.getPendingJobs(params as PendingJobsQueryParams) as Observable<PaginatedResponse<PendingItem>>;
      case 'events':      return this.eventService.getPendingEvents(params as PendingEventsQueryParams) as Observable<PaginatedResponse<PendingItem>>;
      case 'students':    return this.fetchPendingStudents(params as VerificationQueueQueryParams);
    }
  }

  private approveItem(id: string): Observable<any> {
    switch (this.activeEntity()) {
      case 'posts':      return this.postService.approvePost(id);
      case 'community':  return this.communityService.approveCommunity(id);
      case 'business':   return this.businessService.approveBusiness(id);
      case 'jobs':        return this.jobService.approveJob(id);
      case 'events':      return this.eventService.approveEvent(id);
      case 'students':    return this.studentQueue() === 'mentor'
        ? this.studentConnectService.approveMentor(id)
        : this.studentConnectService.approveVerification(id);
    }
  }

  private rejectItem(id: string, reason?: string): Observable<any> {
    switch (this.activeEntity()) {
      case 'posts':      return this.postService.rejectPost(id, reason);
      case 'community':  return this.communityService.rejectCommunity(id, reason);
      case 'business':   return this.businessService.rejectBusiness(id, reason);
      case 'jobs':        return this.jobService.rejectJob(id, reason);
      case 'events':      return this.eventService.rejectEvent(id, reason);
      // No rejected state exists for student verification (canReject() hides
      // every Reject control on this tab) — it's always "request more info".
      case 'students':    return this.studentQueue() === 'mentor'
        ? this.studentConnectService.rejectMentor(id, reason ?? '')
        : this.studentConnectService.requestVerificationInfo(id, reason ?? '');
    }
  }

  private requestMoreInfoItem(id: string, reason: string): Observable<any> {
    switch (this.activeEntity()) {
      case 'posts':      return this.postService.requestMoreInfoPost(id, reason);
      case 'community':  return this.communityService.requestMoreInfoCommunity(id, reason);
      case 'business':   return this.businessService.requestMoreInfoBusiness(id, reason);
      case 'jobs':        return this.jobService.requestMoreInfoJob(id, reason);
      case 'events':      return this.eventService.requestMoreInfoEvent(id, reason);
      case 'students':    return this.studentQueue() === 'mentor'
        ? this.studentConnectService.rejectMentor(id, reason)
        : this.studentConnectService.requestVerificationInfo(id, reason);
    }
  }

  private countObservable(key: EntityKey): Observable<{ count: number; critical?: number }> {
    switch (key) {
      case 'posts':      return this.postService.getPendingCount();
      case 'community':  return this.communityService.getPendingCommunitiesCount();
      case 'business':   return this.businessService.getPendingBusinessesCount();
      case 'jobs':        return this.jobService.getPendingJobsCount();
      case 'events':      return this.eventService.getPendingEventsCount();
      case 'students':    return this.studentConnectService.getVerificationQueueCount().pipe(
        tap((r) => this.studentSubCounts.set({ student: r.count, mentor: r.mentorCount })),
        map((r) => ({ count: r.count + r.mentorCount })),
      );
    }
  }

  /** Verification is keyed by userId (not the profile id), and the queue
   * carries the admin's last request as `lastRejectionReason` — reshape the
   * rows to the `id` / `rejectionReason` names every template path reads. */
  private fetchPendingStudents(params: VerificationQueueQueryParams): Observable<PaginatedResponse<PendingItem>> {
    return this.studentConnectService.listVerificationQueue({ ...params, type: this.studentQueue() }).pipe(
      map((res) => ({
        ...res,
        data: res.data.map((row) => ({
          ...row,
          profileId: row.id,
          id: row.userId,
          rejectionReason: row.lastRejectionReason ?? null,
        })),
      })),
    );
  }

  /** Opens a student's private proof-of-status document (owner/admin only; audit-logged). */
  openStudentDocument(item: PendingItem): void {
    this.studentConnectService.openVerificationDocument(item.id);
  }

  /** Student verification has no rejected state (STUDENT_CONNECT_SPEC.md §4)
   * — only approve / request more info. */
  canReject(): boolean { return this.activeEntity() !== 'students' || this.studentQueue() === 'mentor'; }

  /** A mentor application is approved or rejected (with a reason) — there is no "more info" state for it. */
  canRequestInfo(): boolean { return !(this.activeEntity() === 'students' && this.studentQueue() === 'mentor'); }

  /** Switch between profile verification and mentor applications (Students tab). */
  setStudentQueue(type: 'student' | 'mentor'): void {
    if (this.studentQueue() === type) return;
    this.studentQueue.set(type);
    this.currentPage.set(1);
    this.loadPending();
  }

  loadAllPendingCounts(): void {
    forkJoin({
      posts:     this.countObservable('posts'),
      community: this.countObservable('community'),
      business:  this.countObservable('business'),
      jobs:       this.countObservable('jobs'),
      events:     this.countObservable('events'),
      students:   this.countObservable('students'),
    }).subscribe({
      next: (res) => {
        this.pendingCounts.set({
          posts: res.posts.count, community: res.community.count, business: res.business.count,
          jobs: res.jobs.count, events: res.events.count, students: res.students.count,
        });
        this.criticalPendingCount.set(res.business.critical ?? 0);
      },
      error: () => {},
    });
  }

  private refreshCountForActiveEntity(): void {
    const key = this.activeEntity();
    this.countObservable(key).subscribe({
      next: (res) => {
        this.pendingCounts.update(c => ({ ...c, [key]: res.count }));
        if (key === 'business') this.criticalPendingCount.set(res.critical ?? 0);
      },
      error: () => {},
    });
  }

  // ── Load list ────────────────────────────────────────────────
  loadPending(): void {
    this.loading.set(true);
    this.selectedIds.set(new Set());
    this.selectAll.set(false);
    const params: Record<string, any> = {
      page: this.currentPage(),
      limit: this.pageSize(),
      search: this.filterSearch() || undefined,
      country: this.filterCountry() || undefined,
      dateFrom: this.filterDateFrom() || undefined,
      dateTo: this.filterDateTo() || undefined,
      sortBy: this.backendSortBy(),
      sortDir: this.sortDir(),
    };
    if (this.activeEntity() === 'community') {
      if (this.filterVisibility()) params['visibility'] = this.filterVisibility();
      if (this.filterIsDefault()) params['is_default'] = this.filterIsDefault() === 'true';
    }
    if (this.activeEntity() === 'business' && this.filterCritical()) {
      params['critical'] = this.filterCritical() === 'true';
    }
    this.fetchPending(params).subscribe({
      next: (res: PaginatedResponse<PendingItem>) => {
        this.items.set(res.data);
        this.totalItems.set(res.total);
        this.totalPages.set(res.totalPages);
        this.loading.set(false);
      },
      error: () => {
        this.toast.error('admin.approval.toast.failedLoadPending', { entity: this.tabLabel() });
        this.loading.set(false);
      },
    });
  }

  // ── Filters ──────────────────────────────────────────────────
  onSearchInput(value: string): void {
    this.filterSearch.set(value);
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
    this.searchDebounce = setTimeout(() => { this.currentPage.set(1); this.loadPending(); }, 350);
  }

  applyFilters(): void { this.currentPage.set(1); this.loadPending(); }

  clearFilters(): void {
    this.filterSearch.set('');
    this.filterCountry.set('');
    this.filterDateFrom.set('');
    this.filterDateTo.set('');
    this.filterVisibility.set('');
    this.filterIsDefault.set('');
    this.filterCritical.set('');
    this.applyFilters();
  }

  toggleSort(field: 'joined' | 'name' | 'submitter' | 'meta'): void {
    if (this.sortBy() === field) {
      this.sortDir.set(this.sortDir() === 'asc' ? 'desc' : 'asc');
    } else {
      this.sortBy.set(field);
      this.sortDir.set('desc');
    }
    this.applyFilters();
  }

  /** Posts don't have a "name" or "country" field — their equivalent
   * secondary/meta sort is by community name, which the backend calls
   * 'community' not 'name'/'country'. */
  private backendSortBy(): string {
    switch (this.sortBy()) {
      case 'joined':    return 'joined';
      case 'submitter': return 'submitter';
      case 'name':      return this.activeEntity() === 'posts' ? 'community' : 'name';
      case 'meta':      return this.activeEntity() === 'posts' ? 'community' : 'country';
    }
  }

  onPageSizeChange(size: number): void {
    this.pageSize.set(size);
    this.currentPage.set(1);
    this.loadPending();
  }

  goToPage(page: number): void {
    if (page < 1 || page > this.totalPages() || page === this.currentPage()) return;
    this.currentPage.set(page);
    this.loadPending();
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  getPages(): number[] {
    const total = this.totalPages(), current = this.currentPage(), maxVis = 5;
    let start = Math.max(1, current - Math.floor(maxVis / 2));
    const end = Math.min(total, start + maxVis - 1);
    start = Math.max(1, end - maxVis + 1);
    return Array.from({ length: end - start + 1 }, (_, i) => start + i);
  }

  /** A NEEDS_INFO item isn't actionable by the admin right now — it's waiting on the
   * submitter to resubmit — so it's shown read-only (no checkbox, no approve/reject/
   * request-info) with the reason surfaced instead. Currently only ever true for
   * communities, since that's the only entity whose pending list includes NEEDS_INFO rows. */
  isNeedsInfo(item: PendingItem): boolean { return item['status'] === 'NEEDS_INFO'; }

  /** Items eligible for selection/bulk actions — excludes read-only NEEDS_INFO rows. */
  selectableItems = computed(() => this.items().filter(i => !this.isNeedsInfo(i)));

  // ── Selection ────────────────────────────────────────────────
  toggleSelectAll(): void {
    if (this.selectAll()) {
      this.selectedIds.set(new Set());
      this.selectAll.set(false);
    } else {
      const selectable = this.selectableItems();
      this.selectedIds.set(new Set(selectable.map(i => i.id)));
      this.selectAll.set(selectable.length > 0);
    }
  }

  toggleSelect(id: string): void {
    this.selectedIds.update(ids => {
      const next = new Set(ids);
      if (next.has(id)) next.delete(id); else next.add(id);
      return next;
    });
    const selectable = this.selectableItems();
    this.selectAll.set(this.selectedIds().size === selectable.length && selectable.length > 0);
  }

  isSelected(id: string): boolean { return this.selectedIds().has(id); }

  // ── Single approve / reject ─────────────────────────────────
  requestApprove(item: PendingItem): void { this.confirmApproveTarget.set(item); }
  cancelApproveConfirm(): void { this.confirmApproveTarget.set(null); }

  /**
   * The approve-confirm popup's "who will see this" line. For a Business,
   * this has to match its actual Visibility Type rather than the generic
   * "everyone" wording every other entity uses — a Country Based business
   * is NOT visible to everyone.
   */
  approveVisibilityMessage(item: PendingItem): string {
    const entity = this.activeEntity();
    if (entity === 'business') {
      return this.t(item['visibility_type'] === 'WORLDWIDE'
        ? 'admin.approval.visibleToWorldwide'
        : 'admin.approval.visibleToCountry');
    }
    if (entity === 'jobs') {
      // findPendingOnly() for jobs already maps camelCase via shapeJob() —
      // unlike business, no snake_case fallback needed here.
      return this.t(item['visibilityType'] === 'WORLDWIDE'
        ? 'admin.approval.visibleToWorldwide'
        : 'admin.approval.visibleToCountryJob');
    }
    if (entity === 'students') return this.t('admin.approval.studentApproveInfo');
    return this.t('admin.approval.visibleToEveryone');
  }

  confirmApproveExecute(): void {
    const item = this.confirmApproveTarget();
    if (!item) return;
    this.approvingId.set(item.id);
    this.approveItem(item.id).subscribe({
      next: () => {
        this.items.update(list => list.filter(i => i.id !== item.id));
        this.totalItems.update(v => Math.max(0, v - 1));
        this.toast.success('admin.approval.toast.itemApproved', { entity: this.tabSingular() });
        this.approvingId.set(null);
        this.confirmApproveTarget.set(null);
        this.refreshCountForActiveEntity();
      },
      error: () => {
        this.toast.error('admin.approval.toast.failedApprove');
        this.approvingId.set(null);
        this.confirmApproveTarget.set(null);
      },
    });
  }

  requestReject(item: PendingItem): void {
    this.confirmRejectTarget.set(item);
    this.rejectReason.set('');
  }
  cancelRejectConfirm(): void { this.confirmRejectTarget.set(null); }

  /** Events specifically require a reason (the record is kept, not deleted,
   * so the reason is what tells the creator what to fix before resubmitting)
   * — other entities keep their existing optional-reason behavior. */
  rejectReasonRequired(): boolean {
    return this.activeEntity() === 'events';
  }

  /** The reject-confirm dialog's warning line — events no longer describes a
   * permanent delete (that stopped being true: rejecting an event now only
   * changes its status, same as Community's "marked as rejected" wording),
   * community keeps its own existing copy, everything else keeps warning
   * about the permanent delete that's still accurate for them. */
  rejectWarningKey(): string {
    if (this.activeEntity() === 'events') return 'admin.approval.rejectEventWarning';
    if (this.activeEntity() === 'community') return 'admin.approval.rejectCommunityWarning';
    return 'admin.approval.rejectPermanentWarning';
  }

  confirmRejectExecute(): void {
    const item = this.confirmRejectTarget();
    const reason = this.rejectReason().trim();
    if (!item) return;
    if (this.rejectReasonRequired() && !reason) return;
    this.rejectingId.set(item.id);
    this.rejectItem(item.id, reason || undefined).subscribe({
      next: () => {
        this.items.update(list => list.filter(i => i.id !== item.id));
        this.totalItems.update(v => Math.max(0, v - 1));
        this.toast.success('admin.approval.toast.itemRejected', { entity: this.tabSingular() });
        this.rejectingId.set(null);
        this.confirmRejectTarget.set(null);
        this.refreshCountForActiveEntity();
      },
      // Deliberately does NOT clear confirmRejectTarget — the dialog stays
      // open (with the reason the admin already typed still in place) so
      // they can see the error and retry, instead of silently discarding
      // their input and forcing them to reopen the dialog and start over.
      error: () => {
        this.toast.error('admin.approval.toast.failedReject');
        this.rejectingId.set(null);
      },
    });
  }

  // ── Single request-more-info ─────────────────────────────────
  requestRequestInfo(item: PendingItem): void {
    this.confirmMoreInfoTarget.set(item);
    this.moreInfoReason.set('');
  }
  cancelRequestInfoConfirm(): void { this.confirmMoreInfoTarget.set(null); }

  confirmRequestInfoExecute(): void {
    const item = this.confirmMoreInfoTarget();
    const reason = this.moreInfoReason().trim();
    if (!item || !reason) return;
    this.requestingInfoId.set(item.id);
    this.requestMoreInfoItem(item.id, reason).subscribe({
      next: () => {
        this.items.update(list => list.filter(i => i.id !== item.id));
        this.totalItems.update(v => Math.max(0, v - 1));
        this.toast.success('admin.approval.toast.itemMoreInfoRequested', { entity: this.tabLabel() });
        this.requestingInfoId.set(null);
        this.confirmMoreInfoTarget.set(null);
        this.refreshCountForActiveEntity();
      },
      error: () => {
        this.toast.error('admin.approval.toast.failedRequestMoreInfo');
        this.requestingInfoId.set(null);
        this.confirmMoreInfoTarget.set(null);
      },
    });
  }

  // ── Bulk approve / reject / request-more-info ────────────────
  requestBulkApprove(): void { if (this.selectedCount() > 0) this.confirmBulkApprove.set(true); }
  requestBulkReject(): void {
    if (this.selectedCount() === 0) return;
    this.rejectReason.set('');
    this.confirmBulkReject.set(true);
  }
  requestBulkRequestInfo(): void {
    if (this.selectedCount() === 0) return;
    this.moreInfoReason.set('');
    this.confirmBulkMoreInfo.set(true);
  }
  cancelBulkConfirm(): void {
    this.confirmBulkApprove.set(false);
    this.confirmBulkReject.set(false);
    this.confirmBulkMoreInfo.set(false);
  }

  confirmBulkApproveExecute(): void { this.runBulk('approve'); }
  confirmBulkRejectExecute(): void {
    if (this.rejectReasonRequired() && !this.rejectReason().trim()) return;
    this.runBulk('reject');
  }
  confirmBulkRequestInfoExecute(): void {
    if (!this.moreInfoReason().trim()) return;
    this.runBulk('requestMoreInfo');
  }

  private runBulk(action: 'approve' | 'reject' | 'requestMoreInfo'): void {
    const ids = Array.from(this.selectedIds());
    if (!ids.length) return;
    this.bulkProcessing.set(true);
    const reason = action === 'reject' ? (this.rejectReason().trim() || undefined)
      : action === 'requestMoreInfo' ? this.moreInfoReason().trim()
      : undefined;
    let succeeded = 0, failed = 0, completed = 0;

    const finish = () => {
      this.bulkProcessing.set(false);
      this.confirmBulkApprove.set(false);
      this.confirmBulkReject.set(false);
      this.confirmBulkMoreInfo.set(false);
      const successKey = action === 'approve' ? 'admin.approval.toast.bulkApproved'
        : action === 'reject' ? 'admin.approval.toast.bulkRejected'
        : 'admin.approval.toast.bulkMoreInfoRequested';
      if (succeeded) this.toast.success(successKey, { count: succeeded, entity: this.tabLabel() });
      if (failed) this.toast.error('admin.approval.toast.bulkFailed', { count: failed });
      this.refreshCountForActiveEntity();
      this.loadPending();
    };

    ids.forEach((id) => {
      const obs = action === 'approve' ? this.approveItem(id)
        : action === 'reject' ? this.rejectItem(id, reason)
        : this.requestMoreInfoItem(id, reason as string);
      obs.subscribe({
        next: () => { succeeded++; completed++; if (completed === ids.length) finish(); },
        error: () => { failed++; completed++; if (completed === ids.length) finish(); },
      });
    });
  }

  // ── View detail popup ────────────────────────────────────────
  viewItem(item: PendingItem): void { this.viewingItem.set(item); }
  closeViewItem(): void { this.viewingItem.set(null); }

  // ── Image lightbox — same implementation as the Community post image
  // viewer (community-detail.component.ts's cd-lightbox), not the generic
  // <app-image-viewer> component. ──────────────────────────────────────
  openImagePreview(images: string[], startIndex = 0): void {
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

  // ── Field accessors — the five entities use different field names for
  // the same concept (name/title/content, createdBy/user, image/logo/images). ──
  itemName(item: PendingItem): string {
    if (this.activeEntity() === 'posts') {
      const content = (item['content'] as string | undefined)?.trim();
      if (!content) return `${item['type'] ?? 'General'} post`;
      return content.length > 60 ? content.slice(0, 60) + '…' : content;
    }
    if (this.activeEntity() === 'students') {
      const course = item['course'] as string | undefined;
      return course ? `${item['firstName']} · ${course}` : (item['firstName'] ?? '—');
    }
    return item['name'] ?? item['title'] ?? '—';
  }

  itemSubmitter(item: PendingItem): { displayName?: string; userName?: string } | undefined {
    return this.activeEntity() === 'community' ? item['createdBy'] : item['user'];
  }

  itemThumb(item: PendingItem): string | null {
    switch (this.activeEntity()) {
      case 'community': return item['image'] ?? null;
      case 'business':  return item['logo'] ?? item['images']?.[0] ?? null;
      case 'jobs':       return item['companyLogo'] ?? item['images']?.[0] ?? null;
      case 'events':     return item['images']?.[0] ?? null;
      case 'posts':      return item['images']?.[0] ?? null; // video posts fall back to the player below
      case 'students':   return item['photoUrl'] ?? item['avatar'] ?? null;
      default:           return null;
    }
  }

  /** A post's attached video, so an admin can watch it before approving. */
  itemVideo(item: PendingItem): string | null {
    return this.activeEntity() === 'posts' ? (item['video'] as string | null) ?? null : null;
  }

  itemImages(item: PendingItem): string[] {
    // Community only carries a single `image` field (no `images` array) —
    // fold it into the same shape so the popup's Images section (with its
    // click-to-expand image viewer) picks it up automatically, right after
    // the Rules section.
    if (this.activeEntity() === 'community') {
      return item['image'] ? [item['image']] : [];
    }
    if (this.activeEntity() === 'students') {
      return item['photoUrl'] ? [item['photoUrl']] : [];
    }
    return item['images'] ?? [];
  }

  /** Business's logo / Job's company logo — shown as their own section,
   * separate from the gallery `images` (unlike Community, which has no
   * separate gallery). */
  itemLogo(item: PendingItem): string | null {
    switch (this.activeEntity()) {
      case 'business': return item['logo'] ?? null;
      case 'jobs':      return item['companyLogo'] ?? null;
      default:          return null;
    }
  }

  itemLogoLabel(): string {
    return this.activeEntity() === 'jobs' ? 'admin.approval.section.companyIcon' : 'admin.approval.section.businessIcon';
  }
  itemDescription(item: PendingItem): string {
    if (this.activeEntity() === 'posts') return item['content'] ?? '';
    if (this.activeEntity() === 'students') return item['shortIntro'] ?? '';
    return item['description'] ?? '';
  }

  /** 3rd table column — "Country" for most entities, but posts don't carry
   * a country, so show the community they were posted in instead. */
  itemMetaLabel(): string { return this.activeEntity() === 'posts' ? 'Community' : 'Country'; }
  itemMeta(item: PendingItem): string {
    if (this.activeEntity() === 'posts') return item['community']?.name ?? '—';
    if (this.activeEntity() === 'students') return item['countryName'] ?? '—';
    return item['country'] ?? '—';
  }

  /** Visibility column — community-only, so the table only renders it while
   * the Community tab is active (see approval.component.html). */
  itemVisibility(item: PendingItem): 'Global' | 'Private' | null {
    if (item['is_global']) return 'Global';
    if (item['is_private']) return 'Private';
    return null;
  }

  // ── Rich detail-popup sections — a full field-by-field breakdown per
  // entity, since each carries very different data. ────────────────────
  private fmt(v: unknown): string {
    return (v === null || v === undefined || v === '') ? '—' : String(v);
  }
  private fmtBool(v: unknown): string { return this.t(v ? 'common.yes' : 'common.no'); }
  private fmtList(v: unknown): string {
    return Array.isArray(v) && v.length ? v.join(', ') : '—';
  }
  /** Section field *values* are rendered raw (only the labels go through the
   * translate pipe), so any literal built here has to be resolved up front. */
  private t(key: string): string { return this.translate.instant(key) as string; }

  /**
   * A row per opening day, so an admin reviewing a submission sees the same
   * per-day hours the owner actually entered — not the one-line summary the
   * legacy `opening_hours` column collapses them to.
   */
  private businessHoursFields(item: PendingItem): { label: string; value: string }[] {
    const json = item['opening_hours_json'] as OpeningHoursJson | null | undefined;
    const keys = selectedDayKeys(json);

    if (!keys.length) {
      return [
        { label: 'admin.approval.label.openingHours', value: this.fmt(item['opening_hours']) },
        { label: 'admin.approval.label.openingDays', value: this.fmt(item['opening_days']) },
      ];
    }

    return keys.map((k) => ({
      label: DAY_LABEL_KEYS[k],
      value: json!.days[k]!.is24h
        ? this.t('components.openingHours.open24h')
        : formatDayRange(json!.days[k]!),
    }));
  }

  /**
   * The two extra business galleries, rendered as their own labelled
   * sections alongside the gallery photos so a reviewer can actually see
   * the menu and business cards that were submitted.
   */
  itemImageGroups(item: PendingItem): { labelKey: string; images: string[] }[] {
    if (this.activeEntity() !== 'business') return [];
    return [
      { labelKey: 'components.businessDetail.menuCardImages', images: (item['menu_images'] ?? []) as string[] },
      { labelKey: 'components.businessDetail.businessCardImages', images: (item['card_images'] ?? []) as string[] },
    ].filter((g) => g.images.length > 0);
  }

  itemDetailSections(item: PendingItem): { title: string; icon: string; fields: { label: string; value: string }[] }[] {
    switch (this.activeEntity()) {
      case 'posts':
        return [
          { title: 'admin.approval.section.post', icon: 'bi-file-earmark-text', fields: [
            { label: 'admin.approval.label.type', value: this.fmt(item['type']) },
            { label: 'admin.approval.label.community', value: this.fmt(item['community']?.name) },
          ]},
        ];

      case 'community':
        return [
          { title: 'admin.approval.section.overview', icon: 'bi-info-circle', fields: [
            { label: 'admin.approval.label.category', value: this.fmt(item['category_name']) },
            { label: 'admin.approval.label.country', value: this.fmt(item['country']) },
          ]},
          { title: 'admin.approval.section.visibility', icon: 'bi-eye', fields: [
            { label: 'admin.approval.label.visibility', value: this.t(item['is_global'] ? 'admin.community.visibilityGlobal' : item['is_private'] ? 'admin.community.visibilityPrivate' : 'admin.approval.value.standard') },
            { label: 'admin.approval.label.defaultCommunity', value: this.fmtBool(item['is_default']) },
            { label: 'admin.approval.label.mode', value: this.fmtList((item['community_modes'] as string[] | undefined)?.map((m) => this.t(m === 'HELP' ? 'components.communityForm.mode.help' : m === 'EMERGENCY' ? 'components.communityForm.mode.emergency' : 'components.communityForm.mode.enquire'))) },
          ]},
          { title: 'admin.approval.section.rules', icon: 'bi-list-check', fields: [
            { label: 'admin.approval.label.communityRules', value: this.displayRules(item) },
          ]},
        ];

      case 'business':
        return [
          { title: 'admin.approval.section.overview', icon: 'bi-info-circle', fields: [
            { label: 'admin.approval.label.category', value: this.fmt(item['category']?.name) },
            { label: 'admin.approval.label.address', value: this.fmt(item['address']) },
            { label: 'admin.approval.label.city', value: this.fmt(item['city']) },
            { label: 'admin.approval.label.state', value: this.fmt(item['state']) },
            { label: 'admin.approval.label.country', value: this.fmt(item['country']) },
            { label: 'admin.approval.label.pincode', value: this.fmt(item['pincode']) },
            { label: 'admin.approval.label.visibility', value: this.t(item['visibility_type'] === 'WORLDWIDE'
                ? 'components.businessForm.visibilityWorldwide'
                : 'components.businessForm.visibilityCountry') },
            { label: 'admin.approval.label.businessStatus', value: this.t(item['isActive'] ? 'common.active' : 'common.inactive') },
          ]},
          { title: 'admin.approval.section.contact', icon: 'bi-telephone', fields: [
            { label: 'admin.approval.label.phone', value: this.fmt(item['phone']) },
            { label: 'admin.approval.label.email', value: this.fmt(item['email']) },
            { label: 'admin.approval.label.website', value: this.fmt(item['website']) },
            { label: 'admin.approval.label.whatsapp', value: this.fmt(item['whatsapp']) },
          ]},
          // Structured hours are the source of truth; the free-text columns
          // are only a fallback for businesses submitted before they existed.
          { title: 'admin.approval.section.hours', icon: 'bi-clock', fields: this.businessHoursFields(item) },
        ];

      case 'jobs':
        return [
          { title: 'admin.approval.section.company', icon: 'bi-building', fields: [
            { label: 'admin.approval.label.companyName', value: this.fmt(item['companyName']) },
            { label: 'admin.approval.label.website', value: this.fmt(item['companyWebsite']) },
          ]},
          { title: 'admin.approval.section.role', icon: 'bi-briefcase', fields: [
            { label: 'admin.approval.label.jobType', value: this.fmt(item['jobType']) },
            { label: 'admin.approval.label.workMode', value: this.fmt(item['workMode']) },
            { label: 'admin.approval.label.experience', value: (item['expMin'] != null || item['expMax'] != null) ? `${item['expMin'] ?? 0}–${item['expMax'] ?? '∞'} ${this.t('admin.approval.value.yrs')}` : '—' },
            { label: 'admin.approval.label.education', value: this.fmt(item['education']) },
            { label: 'admin.approval.label.openings', value: this.fmt(item['openings']) },
            { label: 'admin.approval.label.shift', value: this.fmt(item['shiftType']) },
          ]},
          { title: 'admin.approval.section.salary', icon: 'bi-cash-stack', fields: [
            { label: 'admin.approval.label.salary', value: item['salaryHidden']
              ? this.t('admin.approval.value.hidden')
              : (item['salaryMin'] || item['salaryMax'])
                ? `${item['salaryCurrency'] ?? ''} ${item['salaryMin'] ?? '?'} – ${item['salaryMax'] ?? '?'} (${item['salaryType'] ?? ''})`
                : this.fmt(item['salary']) },
          ]},
          { title: 'admin.approval.section.location', icon: 'bi-geo-alt', fields: [
            { label: 'admin.approval.label.city', value: this.fmt(item['city']) },
            { label: 'admin.approval.label.state', value: this.fmt(item['state']) },
            { label: 'admin.approval.label.country', value: this.fmt(item['country']) },
            { label: 'admin.approval.label.address', value: this.fmt(item['fullAddress'] ?? item['location']) },
          ]},
          { title: 'admin.approval.section.contact', icon: 'bi-telephone', fields: [
            { label: 'admin.approval.label.contactPerson', value: this.fmt(item['contactPerson']) },
            { label: 'admin.approval.label.email', value: this.fmt(item['contactEmail']) },
            { label: 'admin.approval.label.phone', value: this.fmt(item['contactPhone']) },
            { label: 'admin.approval.label.applicationUrl', value: this.fmt(item['applicationUrl']) },
          ]},
          { title: 'admin.approval.section.skills', icon: 'bi-stars', fields: [
            { label: 'admin.approval.label.skills', value: this.fmtList(item['skills']) },
          ]},
        ];

      case 'events':
        return [
          { title: 'admin.approval.section.overview', icon: 'bi-info-circle', fields: [
            { label: 'admin.approval.label.category', value: this.fmt(item['eventCategory']) },
            { label: 'admin.approval.label.mode', value: this.fmt(item['eventMode']) },
            { label: 'admin.approval.label.date', value: this.fmt(item['eventDate']) },
            { label: 'admin.approval.label.time', value: item['eventTime'] ? `${item['eventTime']}${item['eventEndTime'] ? ' – ' + item['eventEndTime'] : ''}` : '—' },
            { label: 'admin.approval.label.timezone', value: this.fmt(item['timezone']) },
            { label: 'admin.approval.label.visibility', value: this.t(item['visibilityType'] === 'WORLDWIDE'
                ? 'components.businessForm.visibilityWorldwide'
                : 'components.businessForm.visibilityCountry') },
          ]},
          { title: 'admin.approval.section.location', icon: 'bi-geo-alt', fields: [
            { label: 'admin.approval.label.country', value: this.fmt(item['country']) },
            { label: 'admin.approval.label.location', value: this.fmt(item['location']) },
            { label: 'admin.approval.label.address', value: this.fmt(item['address']) },
            { label: 'admin.approval.label.pincode', value: this.fmt(item['pincode']) },
            { label: 'admin.approval.label.link', value: this.fmt(item['locationLink']) },
          ]},
        ];

      case 'students':
        return [
          { title: 'admin.approval.section.student', icon: 'bi-person-badge', fields: [
            { label: 'admin.approval.label.firstName', value: this.fmt(item['firstName']) },
            { label: 'admin.approval.label.email', value: this.fmt(item['email']) },
            { label: 'admin.approval.label.languages', value: this.fmtList(item['languages']) },
          ]},
          { title: 'admin.approval.section.education', icon: 'bi-mortarboard', fields: [
            { label: 'admin.approval.label.university', value: this.fmt(item['universityName']) },
            { label: 'admin.approval.label.course', value: this.fmt(item['course']) },
            { label: 'admin.approval.label.studyLevel', value: this.fmt(item['studyLevel']) },
            { label: 'admin.approval.label.yearOfStudy', value: this.fmt(item['yearOfStudy']) },
            { label: 'admin.approval.label.academicBackground', value: this.fmt(item['academicBackground']) },
          ]},
          { title: 'admin.approval.section.location', icon: 'bi-geo-alt', fields: [
            { label: 'admin.approval.label.country', value: this.fmt(item['countryName']) },
            { label: 'admin.approval.label.state', value: this.fmt(item['regionName']) },
            { label: 'admin.approval.label.city', value: this.fmt(item['cityName']) },
            { label: 'admin.approval.label.previousCountry', value: this.fmt(item['previousCountryName']) },
          ]},
          { title: 'admin.approval.section.mentoring', icon: 'bi-people', fields: [
            { label: 'admin.approval.label.mentorStatus', value: this.t('user.studentConnect.mentor.status.' + (item['mentorStatus'] ?? 'none')) },
            { label: 'admin.approval.label.studyStatus', value: this.t('user.studentConnect.graduateStatus.' + (item['graduateStatus'] ?? 'current_student')) },
            { label: 'admin.approval.label.guidanceAreas', value: this.fmtList(
              ((item['guidanceAreas'] as string[] | undefined) ?? []).map((k) => this.t('user.studentConnect.guidanceArea.' + k))) },
            { label: 'admin.approval.label.availability', value: this.t('user.studentConnect.availability.' + (item['availabilityStatus'] ?? 'available')) },
            { label: 'admin.approval.label.guidanceType', value: this.t(item['mentoringType'] && item['mentoringType'] !== 'free_chat'
              ? 'user.studentConnect.discover.paidGuidance' : 'user.studentConnect.discover.freeGuidance') },
            { label: 'admin.approval.label.mentorBio', value: this.fmt(item['mentorBio']) },
          ]},
        ];
    }
  }
}
