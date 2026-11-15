import {
  Component, OnInit, OnDestroy, HostListener, ElementRef, ViewChild, inject, signal, computed, effect, viewChildren
} from '@angular/core';
import { CommonModule, DatePipe } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router } from '@angular/router';
import { Observable, Subject, of, takeUntil } from 'rxjs';
import { JobService, JobsQueryParams } from '../../../core/services/job.service';
import { AuthService } from '../../../core/services/auth.service';
import { LayoutService } from '../../../core/services/layout.service';
import { ToastService } from '../../../core/services/toast.service';
import { AuthPromptService } from '../../../core/services/auth-prompt.service';
import { MasterDataService } from '../../../core/services/master-data.service';
import { GeographyService } from '../../../core/services/geography.service';
import { Country, GeoCountry, Division, Job, PaginatedResponse, VisibilityType } from '../../../core/models';
import { SelectOption, SearchableSelectComponent } from '../../../shared/components/searchable-select/searchable-select.component';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { ImageViewerComponent } from '../../../shared/components/image-viewer/image-viewer.component';
import { ImageErrorHandlerDirective } from '../../../shared/directives/image-error-handler.directive';
import { InfiniteScrollDirective } from '../../../shared/directives/infinite-scroll.directive';
import { ScrollLockDirective } from '../../../shared/directives/scroll-lock.directive';
import { formatCompensation } from '../../../shared/utils/job-compensation';
import { to12h } from '../../../shared/utils/opening-hours';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { LanguageService } from '../../../core/services/language.service';
import { TranslationService } from '../../../core/services/translation.service';
import { InlineSpinnerComponent } from '../../../shared/components/inline-spinner/inline-spinner.component';
import { finalize, map } from 'rxjs/operators';
import { enumLabelKey, enumSelectOptions } from '../../../shared/constants/enum-labels';
import { EnumLabelPipe } from '../../../shared/pipes/enum-label.pipe';
import { JobFormModalComponent } from '../../../shared/components/job-form-modal/job-form-modal.component';
import { SaveButtonComponent } from '../../../shared/components/save-button/save-button.component';
import { ShareModalComponent } from '../../../shared/components/share-modal/share-modal.component';
import { ReportModalComponent } from '../../../shared/components/report-modal/report-modal.component';
import { GuestPreviewBannerComponent } from '../../../shared/components/guest-preview-banner/guest-preview-banner.component';
import { ShareService } from '../../../core/services/share.service';
import { ReportService } from '../../../core/services/report.service';
import { ReportReason } from '../../../core/models';
import { CanComponentDeactivate } from '../../../core/guards/unsaved-changes.guard';
import { mailtoHref, telHref } from '../../../shared/utils/contact-links';
import { isAdminRole } from '../../../shared/utils/roles';

// ─── Active filter chip model ────────────────────────────────
export interface FilterChip {
  key:   string;
  label: string;
  value: any;
}

/**
 * How long a Save/Delete popup stays open (with its submit button disabled
 * and showing its spinner) after a successful action, before auto-closing —
 * long enough for the success toast to be clearly visible above the popup
 * rather than the popup vanishing the instant the toast appears.
 */
const CONFIRM_CLOSE_DELAY_MS = 900;

@Component({
  selector: 'app-user-jobs',
  standalone: true,
  imports: [
    CommonModule, FormsModule, DatePipe,
    SearchableSelectComponent, ImageUrlPipe, ImageViewerComponent,
    ImageErrorHandlerDirective, InfiniteScrollDirective, ScrollLockDirective, TranslatePipe, EnumLabelPipe,
    JobFormModalComponent, InlineSpinnerComponent, SaveButtonComponent,
    ShareModalComponent, ReportModalComponent, GuestPreviewBannerComponent],
  templateUrl: './jobs.component.html',
  styleUrls: ['./jobs.component.scss'],
  // Pushes the page's own content left (see :host in the scss) while the
  // Advanced Filters drawer is open, instead of letting the fixed-position
  // drawer just sit on top of — and hide — the right edge of the job list.
  host: { '[class.jb-adv-open]': 'showAdvancedFilters()' },
})
export class UserJobsComponent implements OnInit, OnDestroy, CanComponentDeactivate {
  @ViewChild('jobFormModal') jobFormModal?: JobFormModalComponent;

  hasUnsavedChanges(): boolean {
    return !!this.jobFormModal?.isDirty();
  }

  private translate = inject(TranslateService);
  language = inject(LanguageService);
  private translationService = inject(TranslationService);
  private jobService        = inject(JobService);
  authService               = inject(AuthService);
  private layoutService     = inject(LayoutService);
  private toast             = inject(ToastService);
  private authPromptService = inject(AuthPromptService);
  private masterDataService = inject(MasterDataService);
  private geographyService  = inject(GeographyService);
  protected shareSvc         = inject(ShareService);
  private reportService     = inject(ReportService);
  private route             = inject(ActivatedRoute);
  private router            = inject(Router);
  private destroy$          = new Subject<void>();

  // ─── Data ───────────────────────────────────────────────────
  jobs          = signal<Job[]>([]);
  loading       = signal(true);
  submitting    = signal(false);
  skeletonItems = Array(5);

  // ─── Page tab — 'all' = public browse, 'pending' = the caller's own submissions ──
  pageTab             = signal<'all' | 'pending'>('all');
  myPendingJobsCount  = signal(0);

  // ── All/Pending tabs — sliding active-pill indicator, position/width
  // read from the real active button (same approach as the User Community
  // page's .uc-tab-indicator) instead of a fixed 50%/translateX(100%) split,
  // which ignores the row's flex gap and bleeds onto the neighbouring tab. ──
  private tabButtons = viewChildren<ElementRef<HTMLButtonElement>>('tabBtn');
  tabIndicatorLeft  = signal(0);
  tabIndicatorWidth = signal(0);
  tabIndicatorReady = signal(false);

  // ── Dynamic content translation (Tamil) — job titles/descriptions ──
  isTranslatingJobs = signal(false);
  private translatedJobFields = signal<Map<string, string>>(new Map());

  constructor() {
    effect(() => {
      this.tabButtons();
      this.pageTab();
      this.updateTabIndicator();
    });

    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const jobs = this.jobs();
      if (!isTamil || jobs.length === 0) {
        this.translatedJobFields.set(new Map());
        return;
      }
      this.translateVisibleJobs(jobs, version);
    });
  }

  private translateVisibleJobs(jobs: Job[], requestVersion: number): void {
    const fields: Record<string, string> = {};
    for (const job of jobs) {
      if (job.title) fields[`${job.id}:title`] = job.title;
      // description is the unified current field; legacy records that
      // predate it only ever populated the older sub-fields, so those are
      // translated instead — only when there's no description to fall back to.
      if (job.description) {
        fields[`${job.id}:description`] = job.description;
      } else {
        const legacy = job as unknown as Record<string, string | undefined>;
        for (const field of ['responsibilities', 'qualifications', 'requirements', 'benefits']) {
          if (legacy[field]) fields[`${job.id}:${field}`] = legacy[field]!;
        }
      }
      if (job.rejectionReason) fields[`${job.id}:reason`] = job.rejectionReason;
    }
    if (Object.keys(fields).length === 0) return;

    this.isTranslatingJobs.set(true);
    this.translationService.translateFields(fields, 'ta')
      .pipe(finalize(() => this.isTranslatingJobs.set(false)))
      .subscribe((translated) => {
        if (this.language.languageVersion() !== requestVersion) return;
        this.translatedJobFields.set(new Map(Object.entries(translated)));
      });
  }

  /** Read path templates use instead of `job.title` directly. */
  displayJobTitle(job: Job): string {
    return this.translatedJobFields().get(`${job.id}:title`) ?? job.title;
  }

  /** Read path templates use instead of `job.description` directly. */
  displayJobDescription(job: Job): string | undefined {
    return this.translatedJobFields().get(`${job.id}:description`) ?? job.description ?? undefined;
  }

  /** Read path templates use instead of `job.rejectionReason` directly. */
  displayJobRejectionReason(job: Job): string | undefined {
    return this.translatedJobFields().get(`${job.id}:reason`) ?? job.rejectionReason ?? undefined;
  }

  @HostListener('window:resize')
  onTabRowResize(): void {
    this.updateTabIndicator();
  }

  private updateTabIndicator(): void {
    const idx = this.pageTab() === 'all' ? 0 : 1;
    const btn = this.tabButtons()[idx]?.nativeElement;
    if (!btn) return;
    this.tabIndicatorLeft.set(btn.offsetLeft);
    this.tabIndicatorWidth.set(btn.offsetWidth);
    this.tabIndicatorReady.set(true);
  }

  // ─── Pagination ─────────────────────────────────────────────
  currentPage = signal(1);
  totalPages  = signal(1);
  totalItems  = signal(0);

  // ─── Accordion ───────────────────────────────────────────────
  activeJobId = signal<string | null>(null);
  // Show-more/less for job description sub-fields — keyed by `${jobId}:${field}`
  // so Description/Responsibilities/Qualifications/Requirements/Benefits each
  // expand independently.
  expandedTextFields = signal<Set<string>>(new Set());

  isFieldExpanded(jobId: string, field: string): boolean { return this.expandedTextFields().has(`${jobId}:${field}`); }
  toggleTextField(jobId: string, field: string, event: Event): void {
    event.stopPropagation();
    const key = `${jobId}:${field}`;
    this.expandedTextFields.update(s => {
      const n = new Set(s);
      n.has(key) ? n.delete(key) : n.add(key);
      return n;
    });
  }
  isTextLong(text: string | null | undefined): boolean { return (text?.length ?? 0) > 400; }
  getShortText(text: string): string { return text.substring(0, 400) + '…'; }

  // ─── Image Viewer ────────────────────────────────────────────
  imageViewerOpen = signal(false);
  imageViewerImages = signal<string[]>([]);
  imageViewerInitialIndex = signal(0);

  // ─── Modal ───────────────────────────────────────────────────
  openImageViewer(images: string[], index: number = 0, event: Event): void {
    event.stopPropagation();
    this.imageViewerImages.set(images);
    this.imageViewerInitialIndex.set(index);
    this.imageViewerOpen.set(true);
  }

  closeImageViewer(): void {
    this.imageViewerOpen.set(false);
  }

  // ─── Add/Edit Job modal — the form itself is app-job-form-modal (shared
  // with the admin console), so this page only owns *which* job is being
  // edited and what to do once it saves. ──────────────────────────────
  showAddModal = signal(false);
  editJobId    = signal<string | null>(null);   // null = create mode, set = edit mode

  // ─── Job details popup — List/Grid view's eye icon opens the full
  // job data here instead of expanding it inline (Card view keeps
  // the inline accordion via activeJobId). ─────────────────────
  viewingJob = signal<Job | null>(null);

  openJobDetailsModal(job: Job, event: Event): void {
    event.stopPropagation();
    this.viewingJob.set(job);
  }

  closeJobDetailsModal(): void {
    this.viewingJob.set(null);
  }

  // ─── Delete confirmation modal ───────────────────────────────
  showDeleteConfirm  = signal(false);
  jobToDelete        = signal<Job | null>(null);
  deleting           = signal(false);

  // ─── Share modal ──────────────────────────────────────────────
  shareModalOpen     = signal(false);
  shareTargetJob     = signal<Job | null>(null);

  // ─── Report modal ─────────────────────────────────────────────
  reportModalOpen    = signal(false);
  reportTargetJob    = signal<Job | null>(null);
  reportSubmitting   = signal(false);

  // ─── Computed: current user helpers ─────────────────────────
  currentUserId  = computed(() => this.authService.currentUser()?.id ?? '');
  isAdmin        = computed(() => isAdminRole(this.authService.currentUser()?.role));

  /** Returns true if the logged-in user can edit/delete this job */
  canEditJob(job: Job): boolean {
    return this.isAdmin() || job.userId === this.currentUserId();
  }

  // ─── Master data (dial-code picker only) ─────────────────────────────
  countries     = signal<Country[]>([]);

  dialCodeOptions = computed<SelectOption[]>(() =>
    this.countries().map(c => ({ value: c.dial_code, label: `${c.flag_emoji} ${c.name} (${c.dial_code})` }))
  );

  // ─── Location filter — id-based, from the geography master data, same
  // Country -> State -> City hierarchy Business already uses ───────────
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
  /** State/City only make sense once the location is narrowed to a single country. */
  singleSelectedCountryId = computed<number | null>(() =>
    this.filterCountryIds().length === 1 ? this.filterCountryIds()[0] : null,
  );

  // ═══════════════════════════════════════════════════════════
  // FILTER STATE
  // ═══════════════════════════════════════════════════════════

  // Basic filters
  searchQuery     = signal('');
  filterJobType   = signal('');
  filterWorkMode  = signal('');
  sortBy          = signal<string>('newest');

  /** Card = the full detailed listing (default); List = a dense single-line row. */
  jobViewMode = signal<'card' | 'list'>('card');
  setJobViewMode(mode: 'card' | 'list'): void { this.jobViewMode.set(mode); }

  // Advanced filter panel visibility
  showAdvancedFilters = signal(false);

  // Advanced filters
  filterExpMin        = signal<number | null>(null);
  filterExpMax        = signal<number | null>(null);
  filterSalaryMin     = signal<number | null>(null);
  filterSalaryMax     = signal<number | null>(null);
  filterShiftType     = signal('');
  filterEducation     = signal('');
  filterCompanyName   = signal('');
  filterSkills        = signal('');
  filterVisaSponsorship   = signal('');
  filterReferralAvailable = signal<boolean | null>(null);
  filterSalaryHidden  = signal<boolean | null>(null);
  filterPostedWithin  = signal<number | null>(null);
  filterVisibilityType = signal<VisibilityType | ''>('');

  private searchDebounce: any  = null;
  private filterDebounce: any  = null;

  // ─── Active filter chips ─────────────────────────────────────
  activeFilterChips = computed<FilterChip[]>(() => {
    // Recompute these labels when the reader switches language.
    this.language.currentLang();
    const chips: FilterChip[] = [];
    const add = (key: string, label: string, value: any) => chips.push({ key, label, value });

    if (this.searchQuery())           add('search',       this.translate.instant('filters.search', { value: this.searchQuery() }), this.searchQuery());
    if (this.filterJobType())         add('jobType',      this.translate.instant(enumLabelKey('jobType', this.filterJobType())), this.filterJobType());
    if (this.filterWorkMode())        add('workMode',     this.translate.instant(enumLabelKey('workMode', this.filterWorkMode())), this.filterWorkMode());
    // Country defaults to the viewer's own — only chip it when they've changed it.
    const defaultCountryId = this.getDefaultCountryId();
    if (this.filterCountryIds().length && !(this.filterCountryIds().length === 1 && this.filterCountryIds()[0] === defaultCountryId)) {
      add('country', this.translate.instant('user.jobs.country'), this.filterCountryIds());
    }
    if (this.filterStateId())         add('state',        this.translate.instant('user.jobs.state'), this.filterStateId());
    if (this.filterCityId())          add('city',         this.translate.instant('user.jobs.city'), this.filterCityId());
    if (this.filterCompanyName())     add('companyName',  this.filterCompanyName(), this.filterCompanyName());
    if (this.filterSkills())          add('skills',       this.translate.instant('filters.skill', { value: this.filterSkills() }), this.filterSkills());
    if (this.filterVisaSponsorship()) add('visaSponsorship', this.translate.instant(enumLabelKey('visaSponsorship', this.filterVisaSponsorship())), this.filterVisaSponsorship());
    if (this.filterReferralAvailable() != null) add('referralAvailable', this.translate.instant('user.jobs.referralAvailable'), this.filterReferralAvailable());
    if (this.filterShiftType())       add('shiftType',    this.translate.instant(enumLabelKey('shiftType', this.filterShiftType())), this.filterShiftType());
    if (this.filterEducation())       add('education',    this.translate.instant(enumLabelKey('education', this.filterEducation())), this.filterEducation());
    if (this.filterExpMin() != null)  add('expMin',       this.translate.instant('filters.expMin', { years: this.filterExpMin() }), this.filterExpMin());
    if (this.filterExpMax() != null)  add('expMax',       this.translate.instant('filters.expMax', { years: this.filterExpMax() }), this.filterExpMax());
    if (this.filterSalaryMin() != null) add('salaryMin',  this.translate.instant('filters.salaryMin', { amount: this.filterSalaryMin() }), this.filterSalaryMin());
    if (this.filterSalaryMax() != null) add('salaryMax',  this.translate.instant('filters.salaryMax', { amount: this.filterSalaryMax() }), this.filterSalaryMax());
    if (this.filterSalaryHidden() === true)  add('salaryHidden', this.translate.instant('filters.salaryHidden'), true);
    if (this.filterSalaryHidden() === false) add('salaryHidden', this.translate.instant('filters.salaryShown'), false);
    if (this.filterVisibilityType()) {
      const key = this.filterVisibilityType() === 'WORLDWIDE' ? 'components.businessForm.visibilityWorldwide' : 'components.businessForm.visibilityCountry';
      add('visibilityType', this.translate.instant(key), this.filterVisibilityType());
    }
    if (this.filterPostedWithin() != null) {
      const keys: Record<number, string> = {
        1: 'filters.postedToday', 7: 'filters.postedDays7', 30: 'filters.postedDays30',
      };
      const days = this.filterPostedWithin()!;
      add('postedWithin', keys[days]
        ? this.translate.instant(keys[days])
        : this.translate.instant('filters.postedDaysN', { days }), days);
    }
    return chips;
  });

  activeFilterCount = computed(() => this.activeFilterChips().length);

  // ─── Static Options ─────────────────────────────────────────
  readonly jobTypes    = ['Full-time', 'Part-time', 'Contract', 'Freelance', 'Internship', 'Temporary'];
  readonly jobTypeOptions: SelectOption[] = enumSelectOptions('jobType', this.jobTypes);
  readonly workModes   = ['Remote', 'Hybrid', 'On-site'] as const;
  readonly shiftTypes  = ['Day', 'Night', 'Rotational', 'Flexible'] as const;
  readonly visaSponsorshipFilterValues = ['Available', 'Not Available', 'Not Specified'] as const;

  readonly educationOptions: SelectOption[] = [
    { value: 'None',       label: 'user.jobs.educationOption.none' },
    { value: '8th',        label: 'user.jobs.educationOption.8th' },
    { value: '10th',       label: 'user.jobs.educationOption.10th' },
    { value: '12th',       label: 'user.jobs.educationOption.12th' },
    { value: 'Diploma',    label: 'user.jobs.educationOption.diploma' },
    { value: 'ITI',        label: 'user.jobs.educationOption.iti' },
    { value: 'Any',        label: 'user.jobs.educationOption.any' },
    { value: "Bachelor's", label: 'enums.education.bachelors' },
    { value: "Master's",   label: 'enums.education.masters' },
    { value: 'PhD',        label: 'user.jobs.educationOption.phd' },
  ];

  readonly expOptions: SelectOption[] = [
    { value: 0,  label: 'user.jobs.exp.fresher0' },
    { value: 1,  label: 'user.jobs.exp.y1' },
    { value: 2,  label: 'user.jobs.exp.y2' },
    { value: 3,  label: 'user.jobs.exp.y3' },
    { value: 4,  label: 'user.jobs.exp.y4' },
    { value: 5,  label: 'user.jobs.exp.y5' },
    { value: 7,  label: 'user.jobs.exp.y7' },
    { value: 10, label: 'user.jobs.exp.y10' },
    { value: 15, label: 'user.jobs.exp.y15' },
  ];

  readonly sortOptions: SelectOption[] = [
    { value: 'newest',      label: 'user.jobs.sortOption.newest' },
    { value: 'oldest',      label: 'user.jobs.sortOption.oldest' },
    { value: 'salary_high', label: 'user.jobs.sortOption.salaryHigh' },
    { value: 'salary_low',  label: 'user.jobs.sortOption.salaryLow' },
    { value: 'company_az',  label: 'user.jobs.sortOption.companyAz' },
  ];

  readonly postedWithinOptions: SelectOption[] = [
    { value: 1,  label: 'user.jobs.dateRange.today' },
    { value: 7,  label: 'user.jobs.dateRange.days7' },
    { value: 30, label: 'user.jobs.dateRange.days30' },
  ];

  readonly filterExpOptions: SelectOption[] = [
    { value: 0,  label: 'user.jobs.expShort.fresher' },
    { value: 1,  label: 'user.jobs.expShort.y1' },
    { value: 2,  label: 'user.jobs.expShort.y2' },
    { value: 3,  label: 'user.jobs.expShort.y3' },
    { value: 5,  label: 'user.jobs.expShort.y5' },
    { value: 7,  label: 'user.jobs.expShort.y7' },
    { value: 10, label: 'user.jobs.expShort.y10' },
    { value: 15, label: 'user.jobs.expShort.y15' },
  ];

  // ─── Lifecycle ───────────────────────────────────────────────
  ngOnInit(): void {
    // Default the Location filter to the viewer's own country (empty for a
    // guest — they simply see worldwide jobs until they pick a country
    // themselves — see job-visibility.service.ts).
    const defaultCountryId = this.getDefaultCountryId();
    this.filterCountryIds.set(defaultCountryId ? [defaultCountryId] : []);
    if (defaultCountryId) this.loadDivisions(defaultCountryId);
    this.loadJobs(1);
    this.loadCountries();
    this.loadGeoCountries();

    // "Pending Approval" count is account-scoped — nothing to load for a
    // guest, and the "Pending" tab itself is hidden for them (see template).
    if (this.authService.isAuthenticated()) {
      this.loadMyPendingJobsCount();
    }

    // Shareable direct link — /user/jobs/:id (used by the Share button and
    // the backend's /share/job/:id OG page) opens the Job Details modal for
    // that job. Unlike the legacy ?jobId= query param below, this is a real
    // route param, so the URL stays as-is — bookmarkable/shareable, not
    // stripped after landing.
    const routeJobId = this.route.snapshot.paramMap.get('id');
    if (routeJobId) this.openJobFromRouteParam(routeJobId);

    // Deep-link support — e.g. the Profile page's "My Jobs" tab navigates
    // here with ?jobId=xxx to expand and scroll straight to that job's card.
    this.route.queryParams.subscribe(params => {
      const jobId = params['jobId'];
      if (jobId) this.openJobFromQueryParam(jobId);
      // Deep-link support — e.g. the Profile page's "My Jobs" tab
      // navigates here with ?openAdd=1 to jump straight into Add Job.
      if (params['openAdd']) {
        this.openAddModal();
        this.router.navigate([], {
          relativeTo: this.route,
          queryParams: { openAdd: null },
          queryParamsHandling: 'merge',
          replaceUrl: true,
        });
      }
    });
  }

  /** Same fetch-and-prepend as openJobFromQueryParam, but opens the full
   * Job Details modal (works regardless of card/list/grid view mode) and
   * never touches the URL — the route param already IS the canonical URL. */
  private openJobFromRouteParam(id: string): void {
    this.jobService.getJob(id).subscribe({
      next: job => {
        if (!this.jobs().some(j => j.id === id)) {
          this.jobs.update(list => [job, ...list]);
        }
        this.viewingJob.set(job);
      },
      error: () => this.toast.error('user.jobs.toast.jobNotFoundNoLonger'),
    });
  }

  /** The target job may not be on the currently loaded/filtered page —
   * fetched directly and prepended if it isn't already in `jobs()`. */
  private openJobFromQueryParam(id: string): void {
    this.jobService.getJob(id).subscribe({
      next: job => {
        if (!this.jobs().some(j => j.id === id)) {
          this.jobs.update(list => [job, ...list]);
        }
        setTimeout(() => this.toggleAccordion(id), 60);
      },
      error: () => this.toast.error('user.jobs.toast.jobNotFoundNoLonger'),
    });
    this.router.navigate([], {
      relativeTo: this.route,
      queryParams: { jobId: null },
      queryParamsHandling: 'merge',
      replaceUrl: true,
    });
  }

  setPageTab(tab: 'all' | 'pending'): void {
    if (this.pageTab() === tab) return;
    this.pageTab.set(tab);
    if (tab === 'pending') {
      this.loadMyJobs();
    } else {
      this.loadJobs(1);
    }
  }

  /** "Pending Approval" tab — the caller's own jobs still awaiting admin
   * action: freshly submitted (PENDING) or kicked back for more info (NEEDS_INFO). */
  loadMyJobs(): void {
    this.loading.set(true);
    this.currentPage.set(1);
    this.activeJobId.set(null);
    this.jobService.getMyJobs({ page: 1, limit: 100, approvalStatus: ['PENDING', 'NEEDS_INFO'] }).subscribe({
      next: (res: PaginatedResponse<Job>) => {
        this.jobs.set(res.data);
        this.totalItems.set(res.total);
        this.totalPages.set(1);
        this.loading.set(false);
      },
      error: () => {
        this.toast.error('user.jobs.toast.failedLoadJobs');
        this.loading.set(false);
      },
    });
  }

  loadMyPendingJobsCount(): void {
    this.jobService.getMyJobs({ page: 1, limit: 1, approvalStatus: ['PENDING', 'NEEDS_INFO'] }).subscribe({
      next: (res: PaginatedResponse<Job>) => this.myPendingJobsCount.set(res.total),
      error: () => {},
    });
  }

  ngOnDestroy(): void {
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
    if (this.filterDebounce) clearTimeout(this.filterDebounce);
    this.layoutService.forceSidebarCollapsed.set(false);
    this.destroy$.next();
    this.destroy$.complete();
  }

  // ─── Load countries (dial-code picker only) ──────────────────
  private loadCountries(): void {
    this.masterDataService.getCountries().pipe(takeUntil(this.destroy$)).subscribe({
      next: data => this.countries.set(data),
      error: () => {},
    });
  }

  private loadGeoCountries(): void {
    this.geographyService.getCountries().pipe(takeUntil(this.destroy$)).subscribe({
      next: data => this.geoCountries.set(data),
      error: () => {},
    });
  }

  // ─── Location filter (id-based, cascading) ───────────────────
  /** Guest browse-by-country bar is single-select (bound to the first/only id). */
  onFilterCountryIdsChange(ids: (string | number)[]): void {
    const next = ids.map(Number).filter(n => Number.isInteger(n));
    this.filterCountryIds.set(next);
    this.filterStateId.set(null);
    this.filterCityId.set(null);
    this.divisionOptions.set([]);
    if (next.length === 1) this.loadDivisions(next[0]);
    this.triggerFilteredLoad();
  }

  private loadDivisions(countryId: number): void {
    this.geographyService.getDivisions(countryId).pipe(takeUntil(this.destroy$)).subscribe({
      next: (list) => this.divisionOptions.set(list),
      error: () => this.divisionOptions.set([]),
    });
  }

  onFilterStateChange(value: string | number | null): void {
    this.filterStateId.set(value ? Number(value) : null);
    this.filterCityId.set(null);
    this.triggerFilteredLoad();
  }

  onFilterCityChange(value: string | number | null): void {
    this.filterCityId.set(value ? Number(value) : null);
    this.triggerFilteredLoad();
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
    }).pipe(map(res => res.data.map(c => ({ value: c.id, label: c.name }))));
  };

  // ─── Data Loading — true incremental server paging ────────────
  readonly PAGE_SIZE = 10;
  hasMore     = computed(() => this.jobs().length < this.totalItems());
  loadingMore = signal(false);

  private buildQuery(page: number): JobsQueryParams {
    const query: JobsQueryParams = { page, limit: this.PAGE_SIZE };

    if (this.searchQuery().trim())    query.search      = this.searchQuery().trim();
    if (this.filterJobType())         query.jobType     = this.filterJobType();
    if (this.filterWorkMode())        query.workMode    = this.filterWorkMode();
    if (this.filterCountryIds().length) query.countryIds = this.filterCountryIds().join(',');
    if (this.filterStateId())         query.stateId     = this.filterStateId()!;
    if (this.filterCityId())          query.cityId      = this.filterCityId()!;
    if (this.filterShiftType())       query.shiftType   = this.filterShiftType();
    if (this.filterEducation())       query.education   = this.filterEducation();
    if (this.filterCompanyName())     query.search      = (query.search ? query.search + ' ' : '') + this.filterCompanyName();
    if (this.filterSkills().trim())   query.skills      = this.filterSkills().trim();
    if (this.filterVisaSponsorship()) query.visaSponsorship = this.filterVisaSponsorship() as any;
    if (this.filterReferralAvailable() != null) query.referralAvailable = this.filterReferralAvailable()!;
    if (this.filterExpMin() != null)  query.expMin      = this.filterExpMin()!;
    if (this.filterExpMax() != null)  query.expMax      = this.filterExpMax()!;
    if (this.filterSalaryMin() != null) query.salaryMin = this.filterSalaryMin()!;
    if (this.filterSalaryMax() != null) query.salaryMax = this.filterSalaryMax()!;
    if (this.filterSalaryHidden() != null) query.salaryHidden = this.filterSalaryHidden()!;
    if (this.filterPostedWithin() != null) query.postedWithin = this.filterPostedWithin()!;
    if (this.filterVisibilityType()) query.visibilityType = this.filterVisibilityType() as VisibilityType;
    if (this.sortBy() && this.sortBy() !== 'newest') query.sortBy = this.sortBy() as any;
    return query;
  }

  /** Replace path — used on init, and whenever search/filter/sort changes. Always starts fresh at page 1. */
  loadJobs(page = 1): void {
    this.loading.set(true);
    this.currentPage.set(page);
    this.activeJobId.set(null);

    this.jobService.getJobs(this.buildQuery(page)).subscribe({
      next: (response: PaginatedResponse<Job>) => {
        this.jobs.set(response.data);
        this.totalPages.set(response.totalPages);
        this.totalItems.set(response.total);
        this.loading.set(false);
      },
      error: () => { this.toast.error('user.jobs.toast.failedLoadJobs2'); this.loading.set(false); },
    });
  }

  /** Append path — fired by the infinite-scroll sentinel. Never used for a fresh/replace load. */
  loadMoreJobs(): void {
    if (this.loadingMore() || this.loading() || !this.hasMore()) return;
    const nextPage = this.currentPage() + 1;
    this.loadingMore.set(true);

    this.jobService.getJobs(this.buildQuery(nextPage)).subscribe({
      next: (response: PaginatedResponse<Job>) => {
        this.jobs.update(list => [...list, ...response.data]);
        this.currentPage.set(nextPage);
        this.totalPages.set(response.totalPages);
        this.totalItems.set(response.total);
        this.loadingMore.set(false);
      },
      error: () => { this.toast.error('user.jobs.toast.failedLoadMoreJobs'); this.loadingMore.set(false); },
    });
  }

  // ─── Filter setters ──────────────────────────────────────────
  private triggerFilteredLoad(): void {
    if (this.filterDebounce) clearTimeout(this.filterDebounce);
    this.filterDebounce = setTimeout(() => this.loadJobs(1), 350);
  }

  onSearchInput(event: Event): void {
    const value = (event.target as HTMLInputElement).value;
    this.searchQuery.set(value);
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
    this.searchDebounce = setTimeout(() => this.loadJobs(1), 300);
  }

  clearSearch(): void { this.searchQuery.set(''); this.loadJobs(1); }

  setJobTypeFilter(type: string): void {
    this.filterJobType.set(this.filterJobType() === type ? '' : type);
    this.triggerFilteredLoad();
  }

  setWorkModeFilter(mode: string): void {
    this.filterWorkMode.set(this.filterWorkMode() === mode ? '' : mode);
    this.triggerFilteredLoad();
  }

  setSortBy(value: any): void {
    this.sortBy.set(value ?? 'newest');
    this.loadJobs(1);
  }

  setAdvancedFilter(signal: any, value: any): void {
    signal.set(value ?? null);
    this.triggerFilteredLoad();
  }

  setPostedWithin(days: number | null): void {
    this.filterPostedWithin.set(this.filterPostedWithin() === days ? null : days);
    this.triggerFilteredLoad();
  }

  setSalaryHiddenFilter(val: boolean | null): void {
    this.filterSalaryHidden.set(this.filterSalaryHidden() === val ? null : val);
    this.triggerFilteredLoad();
  }

  /** Advanced Filters lives in a right-side drawer — while it's open, the
   * app shell's sidebar auto-minimizes (via LayoutService) for extra width. */
  toggleAdvancedFilters(): void {
    this.showAdvancedFilters.update(v => !v);
    this.layoutService.forceSidebarCollapsed.set(this.showAdvancedFilters());
  }

  closeAdvancedFilters(): void {
    this.showAdvancedFilters.set(false);
    this.layoutService.forceSidebarCollapsed.set(false);
  }

  // ─── Remove individual filter chip ───────────────────────────
  removeFilter(key: string): void {
    switch (key) {
      case 'search':       this.searchQuery.set('');         break;
      case 'jobType':      this.filterJobType.set('');       break;
      case 'workMode':     this.filterWorkMode.set('');      break;
      case 'country':      this.filterCountryIds.set([]); this.filterStateId.set(null); this.filterCityId.set(null); this.divisionOptions.set([]); break;
      case 'state':        this.filterStateId.set(null); this.filterCityId.set(null); break;
      case 'city':         this.filterCityId.set(null);     break;
      case 'companyName':  this.filterCompanyName.set('');   break;
      case 'skills':       this.filterSkills.set('');        break;
      case 'visaSponsorship':   this.filterVisaSponsorship.set('');   break;
      case 'referralAvailable': this.filterReferralAvailable.set(null); break;
      case 'shiftType':    this.filterShiftType.set('');     break;
      case 'education':    this.filterEducation.set('');     break;
      case 'expMin':       this.filterExpMin.set(null);      break;
      case 'expMax':       this.filterExpMax.set(null);      break;
      case 'salaryMin':    this.filterSalaryMin.set(null);   break;
      case 'salaryMax':    this.filterSalaryMax.set(null);   break;
      case 'salaryHidden': this.filterSalaryHidden.set(null); break;
      case 'postedWithin': this.filterPostedWithin.set(null); break;
      case 'visibilityType': this.filterVisibilityType.set(''); break;
    }
    this.loadJobs(1);
  }

  setVisibilityTypeFilter(v: VisibilityType | ''): void {
    this.filterVisibilityType.set(this.filterVisibilityType() === v ? '' : v);
    this.triggerFilteredLoad();
  }

  getDefaultCountryId(): number | null {
    return this.authService.currentUser()?.countryId ?? null;
  }

  clearAllFilters(): void {
    this.searchQuery.set('');
    this.filterJobType.set('');
    this.filterWorkMode.set('');
    const defaultCountryId = this.getDefaultCountryId();
    this.filterCountryIds.set(defaultCountryId ? [defaultCountryId] : []);
    this.filterStateId.set(null);
    this.filterCityId.set(null);
    this.filterShiftType.set('');
    this.filterEducation.set('');
    this.filterCompanyName.set('');
    this.filterSkills.set('');
    this.filterVisaSponsorship.set('');
    this.filterReferralAvailable.set(null);
    this.filterExpMin.set(null);
    this.filterExpMax.set(null);
    this.filterSalaryMin.set(null);
    this.filterSalaryMax.set(null);
    this.filterSalaryHidden.set(null);
    this.filterPostedWithin.set(null);
    this.filterVisibilityType.set('');
    this.divisionOptions.set([]);
    if (defaultCountryId) this.loadDivisions(defaultCountryId);
    this.sortBy.set('newest');
    this.loadJobs(1);
  }

  /**
   * Whole-card click target — mirrors the same pattern already used for
   * Business/Events listings. Routes to whichever "view details" action
   * the card's own view mode already exposes (the chevron toggle in Card
   * view, the eye-icon modal in Grid/List view), so clicking anywhere on
   * the card does what the small action control used to do alone.
   * Nested interactive elements (edit/delete/view buttons, the accordion
   * body once expanded) stop propagation so they don't also fire this.
   */
  onCardClick(job: Job, event: Event): void {
    if (this.jobViewMode() === 'card') {
      this.toggleAccordion(job.id, event);
    } else {
      this.openJobDetailsModal(job, event);
    }
  }

  // ─── Accordion ───────────────────────────────────────────────
  toggleAccordion(id: string, event?: Event): void {
    if (event) event.stopPropagation();
    const opening = this.activeJobId() !== id;
    this.activeJobId.update(cur => cur === id ? null : id);
    if (opening) {
      // Bring the newly-expanded card's top into view — scoped to this one
      // card element only (never document.body/document.documentElement),
      // so opening a card lower on a long list doesn't require manually
      // scrolling to see its detail.
      setTimeout(() => this.scrollCardIntoView(id), 0);
    }
  }

  /**
   * Scrolls the given card to just below the app's sticky top header
   * (`.top-header`, see user-layout.component.scss) instead of flush to
   * the very top of the viewport — plain `scrollIntoView({block:'start'})`
   * lands the card's top edge at y=0, which the sticky header then
   * overlaps, hiding the first ~64px of the card and reading as an
   * over-scroll to the page top.
   */
  private scrollCardIntoView(id: string): void {
    const cardEl = document.getElementById('job-card-' + id);
    if (!cardEl) return;
    const headerEl = document.querySelector('.top-header');
    const headerOffset = (headerEl?.getBoundingClientRect().height ?? 0) + 16;
    const cardTop = cardEl.getBoundingClientRect().top + window.scrollY;
    window.scrollTo({ top: cardTop - headerOffset, behavior: 'smooth' });
  }

  // ─── Add/Edit Job modal ───────────────────────────────────────
  // Guests see the full form too — the modal redirects them to registration
  // only when they actually try to submit.
  openAddModal(): void {
    this.editJobId.set(null);
    this.showAddModal.set(true);
  }

  /** Open the modal pre-filled with an existing job for editing */
  openEditModal(job: Job, event: Event): void {
    event.stopPropagation();
    // No prefetch here: the modal loads the full record itself.
    this.editJobId.set(job.id);
    this.showAddModal.set(true);
  }

  closeAddModal(): void {
    this.showAddModal.set(false);
    this.editJobId.set(null);
  }

  onJobSaved(job: Job): void {
    const wasEditing = this.editJobId() !== null;
    if (wasEditing) {
      this.jobs.update(list => list.map(j => j.id === job.id ? job : j));
    } else if (job.status === 'PENDING') {
      this.loadMyPendingJobsCount();
      if (this.pageTab() === 'pending') {
        this.jobs.update(list => [job, ...list]);
        this.totalItems.update(v => v + 1);
      }
    } else {
      this.jobs.update(list => [job, ...list]);
      this.totalItems.update(v => v + 1);
    }
    if (wasEditing && job.status === 'PENDING') this.loadMyPendingJobsCount();
  }

  onJobSavedChange(job: Job, saved: boolean): void {
    this.jobs.update(list => list.map(j => j.id === job.id ? { ...j, isSaved: saved } : j));
    this.viewingJob.update(j => j && j.id === job.id ? { ...j, isSaved: saved } : j);
  }

  // ── "I'm Interested" — the lightweight applicant-side signal; "Apply
  // Now"/mailto: itself is external and has no in-app record, so this is
  // the only thing that can notify the poster in-app. ──
  togglingInterest = signal<string | null>(null);

  toggleInterest(job: Job, event: Event): void {
    event.stopPropagation();
    if (this.togglingInterest() === job.id) return;
    if (!this.authService.isAuthenticated()) { this.authPromptService.prompt(); return; }

    this.togglingInterest.set(job.id);
    const wasInterested = !!job.isInterested;
    const action$ = wasInterested ? this.jobService.withdrawInterest(job.id) : this.jobService.expressInterest(job.id);

    const patch = (interested: boolean) => {
      this.jobs.update(list => list.map(j => j.id === job.id ? { ...j, isInterested: interested } : j));
      this.viewingJob.update(j => j && j.id === job.id ? { ...j, isInterested: interested } : j);
    };
    patch(!wasInterested);

    action$.subscribe({
      next: () => this.togglingInterest.set(null),
      error: () => {
        patch(wasInterested);
        this.toast.error(wasInterested ? 'user.jobs.failedWithdrawInterest' : 'user.jobs.failedExpressInterest');
        this.togglingInterest.set(null);
      },
    });
  }

  // ─── Delete confirmation modal ───────────────────────────────
  openDeleteConfirm(job: Job, event: Event): void {
    event.stopPropagation();
    this.jobToDelete.set(job);
    this.showDeleteConfirm.set(true);
  }

  closeDeleteConfirm(): void {
    this.showDeleteConfirm.set(false);
    this.jobToDelete.set(null);
  }

  confirmDeleteJob(): void {
    const job = this.jobToDelete();
    if (!job) return;
    this.deleting.set(true);

    this.jobService.deleteJob(job.id).subscribe({
      next: () => {
        this.jobs.update(list => list.filter(j => j.id !== job.id));
        this.totalItems.update(v => v - 1);
        if (this.activeJobId() === job.id) this.activeJobId.set(null);
        this.toast.success('user.jobs.toast.jobDeletedSuccessfully');
        setTimeout(() => { this.closeDeleteConfirm(); this.deleting.set(false); }, CONFIRM_CLOSE_DELAY_MS);
      },
      error: () => { this.toast.error('user.jobs.toast.failedDeleteJob'); this.deleting.set(false); },
    });
  }

  // ─── Display Helpers ─────────────────────────────────────────
  getSalaryDisplay(job: Job): string {
    return formatCompensation(job, (key, params) => this.translate.instant(key, params));
  }

  getExperienceLabel(job: Job): string {
    if (job.expMin == null && job.expMax == null) return '';
    if (job.expMin === 0 && job.expMax == null) return this.translate.instant('jobs.value.expFresher');
    if (job.expMin != null && job.expMax != null) return this.translate.instant('jobs.value.expRange', { min: job.expMin, max: job.expMax });
    if (job.expMin != null) return this.translate.instant('jobs.value.expMinPlus', { min: job.expMin });
    return this.translate.instant('jobs.value.expUpTo', { max: job.expMax });
  }

  /**
   * `workMode` — not the separate `isRemote` flag — is the single source of
   * truth for what's displayed here. The two used to be independently
   * settable in the Add/Edit Job form and could drift apart (a job could be
   * work_mode='On-site' with is_remote=true), which is exactly what made
   * On-site jobs wrongly show "Remote" on cards/detail. The backend now
   * derives is_remote from workMode on every save, but this display logic
   * reads workMode directly regardless, so it can never regress.
   */
  getLocationDisplay(job: Job): string {
    if (job.workMode === 'Remote') return this.translate.instant('jobs.value.remote');
    const parts = [job.city, job.state, job.country].filter(Boolean);
    return parts.join(', ') || job.location || '';
  }

  /**
   * Remote: the country here is the applicant-country eligibility
   * restriction ("Germany applicants only"), independent of Work Mode —
   * unchanged from before. Hybrid: prefixes the physical address with a
   * "Hybrid" label so it isn't mistaken for a plain On-site address.
   */
  getLocationSubtext(job: Job): string {
    if (job.workMode === 'Remote') {
      return job.country ? this.translate.instant('jobs.value.applicantsOnly', { country: job.country }) : '';
    }
    const address = job.fullAddress || (job.pincode ? this.translate.instant('jobs.value.postcode', { code: job.pincode }) : '');
    if (job.workMode === 'Hybrid') {
      const hybridLabel = this.translate.instant('enums.workMode.hybrid');
      return address ? `${hybridLabel} · ${address}` : hybridLabel;
    }
    return address;
  }

  /**
   * Formats workStartTime/workEndTime (stored as 24h "HH:mm") into the
   * same 12-hour AM/PM text the Add/Edit picker already shows, using the
   * same to12h() the Business module's opening hours already rely on —
   * one proven conversion, not a second reimplementation that could drift
   * out of sync or introduce its own AM/PM bug. Job Detail previously
   * showed the raw 24h string with no AM/PM at all, which is exactly what
   * made it inconsistent with the picker.
   *
   * Overnight shifts (e.g. 10:00 PM → 6:00 AM) are detected the same way
   * isOpenNow() does for Business hours — lexicographic end < start means
   * the shift crosses midnight — and flagged rather than silently
   * displayed as if the end time were earlier the same day.
   */
  getWorkingHoursDisplay(job: Job): { start: string; end: string; overnight: boolean } | null {
    if (!job.workStartTime || !job.workEndTime) return null;
    return {
      start: to12h(job.workStartTime),
      end: to12h(job.workEndTime),
      overnight: job.workEndTime < job.workStartTime,
    };
  }

  getCompanyLogoSrc(job: Job): string | null {
    return job.companyLogo ?? (job.images?.length ? job.images[0] : null);
  }

  hasDescription(job: Job): boolean {
    return !!(job.description || job.responsibilities || job.qualifications || job.requirements || job.benefits);
  }

  getFirstSkills(job: Job, max = 3): string[] {
    return (job.skills ?? []).slice(0, max);
  }

  getExtraSkillsCount(job: Job, max = 3): number {
    return Math.max(0, (job.skills?.length ?? 0) - max);
  }

  shareJob(job: Job, event: Event): void {
    event.stopPropagation();
    this.shareTargetJob.set(job);
    this.shareModalOpen.set(true);
  }

  closeShareModal(): void {
    this.shareModalOpen.set(false);
    this.shareTargetJob.set(null);
  }

  reportJob(job: Job, event: Event): void {
    event.stopPropagation();
    this.reportTargetJob.set(job);
    this.reportModalOpen.set(true);
  }

  closeReportModal(): void {
    this.reportModalOpen.set(false);
    this.reportTargetJob.set(null);
  }

  submitJobReport(payload: { reason: ReportReason; details?: string }): void {
    const job = this.reportTargetJob();
    if (!job) return;
    this.reportSubmitting.set(true);
    this.reportService.createReport('JOB', job.id, payload.reason, payload.details).subscribe({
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

  getShareUrl(job: Job): string {
    return this.shareSvc.getShareUrl('job', job.id);
  }

  /** Touch-primary devices (phones/tablets) get the native mail/dialer
   * hand-off; anything else (including a narrow desktop browser window —
   * width alone isn't a reliable signal here) copies instead, since a
   * desktop `mailto:`/`tel:` click with no default app configured just
   * shows Windows' "Select an app" dialog instead of doing anything useful. */
  protected isTouchDevice(): boolean {
    return typeof window !== 'undefined' && !!window.matchMedia?.('(pointer: coarse)').matches;
  }

  onEmailClick(email: string | undefined, event: Event): void {
    event.preventDefault();
    event.stopPropagation();
    if (!email) return;
    if (this.isTouchDevice()) { window.location.href = mailtoHref(email); return; }
    navigator.clipboard.writeText(email)
      .then(() => this.toast.success('user.jobs.toast.emailCopied'))
      .catch(() => this.toast.error('user.jobs.toast.failedCopyEmail'));
  }

  onPhoneClick(phone: string | undefined, event: Event): void {
    event.preventDefault();
    event.stopPropagation();
    if (!phone) return;
    if (this.isTouchDevice()) { window.location.href = telHref(phone); return; }
    navigator.clipboard.writeText(phone)
      .then(() => this.toast.success('user.jobs.toast.phoneCopied'))
      .catch(() => this.toast.error('user.jobs.toast.failedCopyPhone'));
  }

  getShareText(job: Job): string {
    return job.companyName ? `${job.title} at ${job.companyName}` : job.title;
  }

  // ─── Card Helpers ────────────────────────────────────────────
  getJobTypeBadgeClass(type: string | undefined): string {
    const m: Record<string, string> = {
      'Full-time': 'jb-badge jb-badge--fulltime', 'Part-time': 'jb-badge jb-badge--parttime',
      'Contract':  'jb-badge jb-badge--contract',  'Freelance': 'jb-badge jb-badge--freelance',
      'Internship':'jb-badge jb-badge--internship', 'Temporary':'jb-badge jb-badge--temporary',
    };
    return m[type ?? ''] ?? 'jb-badge jb-badge--default';
  }

  getWorkModeBadgeClass(mode: string | undefined): string {
    const m: Record<string, string> = {
      'Remote': 'jb-badge jb-badge--remote',
      'Hybrid': 'jb-badge jb-badge--hybrid',
      'On-site':'jb-badge jb-badge--onsite',
    };
    return m[mode ?? ''] ?? 'jb-badge jb-badge--onsite';
  }

  getPosterInitials(job: Job): string {
    const name = job.companyName ?? job.user?.displayName ?? job.user?.userName ?? '?';
    return name.split(' ').map((n: string) => n[0]).slice(0, 2).join('').toUpperCase();
  }

  getContactInitials(job: Job): string {
    const name = job.contactPerson ?? job.companyName ?? '?';
    return name.split(' ').map((n: string) => n[0]).slice(0, 2).join('').toUpperCase();
  }

  getAvatarColor(job: Job): string {
    const colors = ['#F59E0B','#10B981','#3B82F6','#8B5CF6','#F97316','#06B6D4','#EC4899','#6366F1'];
    const name = job.companyName ?? job.user?.userName ?? job.id ?? '';
    let hash = 0;
    for (let i = 0; i < name.length; i++) hash = name.charCodeAt(i) + ((hash << 5) - hash);
    return colors[Math.abs(hash) % colors.length];
  }

  truncate(text: string | undefined, len: number): string {
    if (!text) return '';
    return text.length > len ? text.substring(0, len) + '…' : text;
  }

  /** Extract typed value from an input event — avoids 'as' casts in templates */
  inputVal(event: Event): string { return (event.target as HTMLInputElement).value; }
  inputNum(event: Event): number | null { const v = (event.target as HTMLInputElement).value; return v ? +v : null; }

}
