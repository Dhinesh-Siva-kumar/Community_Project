import { Component, DestroyRef, computed, inject, signal, effect } from '@angular/core';
import { DatePipe, NgClass } from '@angular/common';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { ReactiveFormsModule, FormsModule, FormBuilder, FormGroup, Validators, AbstractControl, ValidationErrors, ValidatorFn } from '@angular/forms';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { Observable, Subscription, combineLatest, of } from 'rxjs';
import { map, finalize } from 'rxjs/operators';
import { AuthService } from '../../../core/services/auth.service';
import { ChatService } from '../../../core/services/chat.service';
import { PostService } from '../../../core/services/post.service';
import { ShareService } from '../../../core/services/share.service';
import { ToastService } from '../../../core/services/toast.service';
import { UserService } from '../../../core/services/user.service';
import { BusinessService } from '../../../core/services/business.service';
import { CommunityService } from '../../../core/services/community.service';
import { JobService } from '../../../core/services/job.service';
import { EventService } from '../../../core/services/event.service';
import { GeographyService } from '../../../core/services/geography.service';
import { NotificationService } from '../../../core/services/notification.service';
import { ReelService } from '../../../core/services/reel.service';
import { LanguageService } from '../../../core/services/language.service';
import { TranslationService } from '../../../core/services/translation.service';
import {
  MemberProfile, Post, ProfileActivity, ProfileCommunity, User, Business, Community, Job,
  Event as CommunityEvent, CountryAddressConfig, Division, NotificationType, ALL_NOTIFICATION_TYPES, BlockedMember, Reel,
} from '../../../core/models';
import { notificationTypeLabel } from '../../../shared/utils/notification-display';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { EnumLabelPipe } from '../../../shared/pipes/enum-label.pipe';
import { ImageErrorHandlerDirective } from '../../../shared/directives/image-error-handler.directive';
import { ScrollLockDirective } from '../../../shared/directives/scroll-lock.directive';
import { PostVideoComponent } from '../../../shared/components/post-video/post-video.component';
import { ImageViewerComponent } from '../../../shared/components/image-viewer/image-viewer.component';
import { SaveButtonComponent } from '../../../shared/components/save-button/save-button.component';
import { ToggleComponent } from '../../../shared/components/toggle/toggle.component';
import { SearchableSelectComponent, SelectOption } from '../../../shared/components/searchable-select/searchable-select.component';
import { ProfileInfoCardComponent } from '../../../shared/components/profile-info-card/profile-info-card.component';
import { ProfileProgressComponent } from '../../../shared/components/profile-progress/profile-progress.component';
import { BusinessFormModalComponent } from '../../../shared/components/business-form-modal/business-form-modal.component';
import { BusinessDeleteModalComponent } from '../../../shared/components/business-delete-modal/business-delete-modal.component';
import { CommunityFormModalComponent } from '../../../shared/components/community-form-modal/community-form-modal.component';
import { CommunityDeleteModalComponent } from '../../../shared/components/community-delete-modal/community-delete-modal.component';
import { MyReelsComponent } from '../reels/my-reels/my-reels.component';
import { ReelTileComponent } from '../reels/reel-tile/reel-tile.component';
import { timeAgo } from '../../../shared/utils/time-ago';

export type ProfileTabId =
  | 'posts' | 'activity' | 'communities' | 'media'
  | 'businesses' | 'jobs' | 'events' | 'saved' | 'settings' | 'reels';
/** Shown to everyone (including viewing yourself) — reachable from the overflow ("More") menu. */
const BASE_TAB_IDS: ProfileTabId[] = ['posts', 'activity', 'communities'];
/** Appended only when viewing your own profile — management/settings, never shown to others. */
const SELF_TAB_IDS: ProfileTabId[] = ['businesses', 'jobs', 'events', 'saved', 'settings'];
/** Primary, always-visible icon tabs — Instagram's grid/reels row. 'media' is the square-tile grid, relabeled "Posts" visually. */
const PRIMARY_TAB_IDS: ProfileTabId[] = ['media', 'reels'];
const TAB_ICONS: Record<ProfileTabId, string> = {
  posts: 'bi-journal-text',
  activity: 'bi-activity', communities: 'bi-people', media: 'bi-grid-3x3',
  businesses: 'bi-shop', jobs: 'bi-briefcase', events: 'bi-calendar-event',
  saved: 'bi-bookmark', settings: 'bi-gear', reels: 'bi-camera-reels',
};

type LoadState = 'loading' | 'ready' | 'notfound' | 'error';

/** A paginated list that loads one page at a time. */
interface PagedList<T> { items: T[]; page: number; hasMore: boolean; loading: boolean; loaded: boolean }
const emptyList = <T>(): PagedList<T> => ({ items: [], page: 0, hasMore: true, loading: false, loaded: false });

/** A cursor-paginated list (reels' `/search` endpoint, unlike everything else here, pages by cursor not page number). */
interface CursorList<T> { items: T[]; cursor: string | null; hasMore: boolean; loading: boolean; loaded: boolean }
const emptyCursorList = <T>(): CursorList<T> => ({ items: [], cursor: null, hasMore: true, loading: false, loaded: false });

/** Country-aware postal code validator — mirrors business-form-modal.component.ts's. */
function postalCodeValidator(regex: string | null): ValidatorFn {
  return (c: AbstractControl): ValidationErrors | null => {
    const v = ((c.value as string) ?? '').trim();
    if (!v || !regex) return null;
    try { return new RegExp(regex).test(v) ? null : { postalFormat: true }; }
    catch { return null; }
  };
}

/**
 * The one profile page, for any member and for yourself (`/profile/:userId`). Viewing your own id
 * additionally unlocks the management tabs (Businesses/Jobs/Events/Saved/Settings/Reels) and
 * inline edit-in-place on About — this used to be a second, separate page at `/user/profile`,
 * which now just redirects here. Everything is fetched by the id in the URL, and all state is
 * reset when the id changes, so navigating profile -> profile never shows stale data.
 * Privacy is enforced by the API (explicit allow-list, block pairs -> 404); the page only renders it.
 */
@Component({
  selector: 'app-public-profile',
  standalone: true,
  imports: [
    DatePipe, NgClass, RouterLink, TranslatePipe, ImageUrlPipe, EnumLabelPipe, ImageErrorHandlerDirective,
    ReactiveFormsModule, FormsModule, ScrollLockDirective,
    PostVideoComponent, ImageViewerComponent, SaveButtonComponent, ToggleComponent, SearchableSelectComponent,
    ProfileInfoCardComponent, ProfileProgressComponent,
    BusinessFormModalComponent, BusinessDeleteModalComponent, CommunityFormModalComponent, CommunityDeleteModalComponent,
    MyReelsComponent, ReelTileComponent,
  ],
  templateUrl: './public-profile.component.html',
  styleUrls: ['./public-profile.component.scss'],
})
export class PublicProfileComponent {
  private route = inject(ActivatedRoute);
  protected router = inject(Router);
  private destroyRef = inject(DestroyRef);
  protected auth = inject(AuthService);
  private chat = inject(ChatService);
  private users = inject(UserService);
  private posts = inject(PostService);
  private share = inject(ShareService);
  private toast = inject(ToastService);
  private businessService = inject(BusinessService);
  private communityService = inject(CommunityService);
  private jobService = inject(JobService);
  private eventService = inject(EventService);
  private geographyService = inject(GeographyService);
  private notificationService = inject(NotificationService);
  private reelService = inject(ReelService);
  private fb = inject(FormBuilder);
  private translate = inject(TranslateService);
  language = inject(LanguageService);
  private translationService = inject(TranslationService);

  readonly tabIcons = TAB_ICONS;
  readonly timeAgo = timeAgo;

  userId = signal<string | null>(null);
  state = signal<LoadState>('loading');
  profile = signal<MemberProfile | null>(null);
  tab = signal<ProfileTabId>('media');

  postList = signal<PagedList<Post>>(emptyList<Post>());
  mediaList = signal<PagedList<Post>>(emptyList<Post>());
  activityList = signal<PagedList<ProfileActivity>>(emptyList<ProfileActivity>());
  communityList = signal<PagedList<ProfileCommunity>>(emptyList<ProfileCommunity>());

  starting = signal(false);
  menuOpen = signal(false);
  blockBusy = signal(false);
  followBusy = signal(false);
  followMenuOpen = signal(false);
  viewerOpen = signal(false);
  viewerImages = signal<string[]>([]);
  viewerIndex = signal(0);

  private inflight: Subscription[] = [];

  isSelf = computed(() => !!this.profile()?.isSelf);
  location = computed(() => {
    const p = this.profile();
    return [p?.city, p?.state, p?.country].filter(Boolean).join(', ');
  });
  headline = computed(() => {
    const p = this.profile();
    return [p?.occupation, p?.company].filter(Boolean).join(' · ');
  });
  educationLine = computed(() => {
    const p = this.profile();
    return [p?.institution, p?.course, p?.graduationYear ? String(p.graduationYear) : null].filter(Boolean).join(' · ');
  });
  initial = computed(() => (this.profile()?.displayName || this.profile()?.userName || '?').trim().charAt(0).toUpperCase());
  hasEducation = computed(() => {
    const p = this.profile();
    return !!(p?.institution || p?.course || p?.graduationYear);
  });
  hasLinks = computed(() => !!(this.profile()?.website || this.profile()?.linkedinUrl));

  /** Instagram-style primary icon-tab row, under the header — always visible, no text labels. */
  primaryTabIds = computed<ProfileTabId[]>(() =>
    this.reelsEnabled() ? PRIMARY_TAB_IDS : PRIMARY_TAB_IDS.filter(t => t !== 'reels'),
  );
  /** Everything else, reachable from the "More" overflow dropdown next to the primary row. */
  overflowTabIds = computed<ProfileTabId[]>(() =>
    this.isSelf() ? [...BASE_TAB_IDS, ...SELF_TAB_IDS] : BASE_TAB_IDS,
  );
  /** All switchable tabs, for keyboard arrow-navigation and the query-param guard. */
  tabIds = computed<ProfileTabId[]>(() => [...this.primaryTabIds(), ...this.overflowTabIds()]);

  // ── Self-service: edit-in-place on About, and all the management tabs ──
  editMode = signal(false);
  savingProfile = signal(false);
  avatarFile = signal<File | null>(null);
  newInterest = signal('');

  profileForm!: FormGroup;
  passwordForm!: FormGroup;
  occupationType = signal<'PROFESSIONAL' | 'STUDENT'>('PROFESSIONAL');
  showPasswordSection = signal(false);
  changingPassword = signal(false);

  countryConfig = signal<CountryAddressConfig | null>(null);
  adminLevels = computed(() => this.countryConfig()?.divisionLevels ?? []);
  division1Options = signal<Division[]>([]);
  division2Options = signal<Division[]>([]);
  division1Loading = signal(false);
  division2Loading = signal(false);
  division1SelectOptions = computed<SelectOption[]>(() => this.division1Options().map(d => ({ value: d.id, label: d.name })));
  division2SelectOptions = computed<SelectOption[]>(() => this.division2Options().map(d => ({ value: d.id, label: d.name })));
  selectedDivision1Name = signal<string | null>(null);
  selectedDivision2Name = signal<string | null>(null);
  selectedCityOption = signal<SelectOption | null>(null);
  selectedCityName = signal<string | null>(null);
  private cityNameCache = new Map<number, string>();

  citySearchFn = (query: string): Observable<SelectOption[]> => {
    const countryId = this.profileForm.get('countryId')?.value ? Number(this.profileForm.get('countryId')?.value) : undefined;
    const divisionId = this.getLeafDivisionId() ?? undefined;
    if (!countryId) return of([]);
    return this.geographyService.searchCities({ divisionId, countryId: divisionId ? undefined : countryId, search: query, page: 1, limit: 20 }).pipe(
      map(res => {
        res.data.forEach(c => this.cityNameCache.set(c.id, c.name));
        return res.data.map(c => ({ value: c.id, label: c.name }));
      }),
    );
  };

  profCatOptions: SelectOption[] = [
    'Technology', 'Healthcare', 'Education', 'Finance', 'Legal',
    'Marketing', 'Design', 'Engineering', 'Sales', 'Construction',
    'Hospitality', 'Retail', 'Real Estate', 'Other',
  ].map(c => ({ value: c, label: c }));

  occupationTypeOptions: SelectOption[] = [
    { value: 'PROFESSIONAL', label: 'user.profile.occupationOption.professional' },
    { value: 'STUDENT', label: 'user.profile.occupationOption.student' },
  ];

  reelsEnabled = signal(false);
  /** Another member's public reels grid (self uses <app-my-reels mode="mine"> instead, which already covers every status). */
  otherReelsList = signal<CursorList<Reel>>(emptyCursorList<Reel>());

  myBusinesses = signal<Business[]>([]);
  loadingBusinesses = signal(false);
  showBusinessModal = signal(false);
  editBusinessId = signal<string | null>(null);
  showDeleteBusinessModal = signal(false);
  businessToDelete = signal<Business | null>(null);

  ownedCommunities = signal<Community[]>([]);
  loadingOwnedCommunities = signal(false);
  showCommunityModal = signal(false);
  editCommunityId = signal<string | null>(null);
  showDeleteCommunityModal = signal(false);
  communityToDelete = signal<Community | null>(null);

  myJobs = signal<Job[]>([]);
  loadingJobs = signal(false);
  deletingJobId = signal<string | null>(null);

  myPosts = signal<Post[]>([]);
  loadingMyPosts = signal(false);
  deletingPostId = signal<string | null>(null);
  postStatusCounts = computed(() => {
    const posts = this.myPosts();
    return {
      pending: posts.filter(p => p.status === 'PENDING').length,
      approved: posts.filter(p => p.status === 'APPROVED').length,
      rejected: posts.filter(p => p.status === 'REJECTED').length,
    };
  });

  myEvents = signal<CommunityEvent[]>([]);
  loadingEvents = signal(false);
  deletingEventId = signal<string | null>(null);

  savedFilter = signal<'jobs' | 'business' | 'posts' | 'events' | 'reels'>('jobs');
  savedJobs = signal<Job[]>([]);
  savedBusinesses = signal<Business[]>([]);
  savedPosts = signal<Post[]>([]);
  savedEvents = signal<CommunityEvent[]>([]);
  loadingSavedJobs = signal(false);
  loadingSavedBusinesses = signal(false);
  loadingSavedPosts = signal(false);
  loadingSavedEvents = signal(false);

  preferencesLoading = signal(true);
  mutedTypes = signal<Set<NotificationType>>(new Set());
  emailDigestEnabled = signal(false);
  readonly allNotificationTypes = ALL_NOTIFICATION_TYPES;
  blockedMembers = signal<BlockedMember[]>([]);
  deleteConfirmText = signal('');
  deletingAccount = signal(false);

  selfChatAllowed = computed(() => this.auth.currentUser()?.chatAllowed !== false);

  isTranslatingReasons = signal(false);
  private translatedReasons = signal<Map<string, string>>(new Map());

  displayRejectionReason(item: { id: string; rejectionReason?: string | null }): string | undefined {
    return this.translatedReasons().get(item.id) ?? item.rejectionReason ?? undefined;
  }

  constructor() {
    this.profileForm = this.fb.group({
      displayName: ['', [Validators.required, Validators.minLength(2), Validators.maxLength(60)]],
      email: ['', [Validators.email]],
      phoneNo: ['', [Validators.maxLength(20)]],
      whatsappNo: ['', [Validators.maxLength(20)]],
      bio: ['', [Validators.maxLength(300)]],
      countryId: [null],
      division1Id: [null],
      division2Id: [null],
      cityId: [null],
      pincode: ['', [Validators.maxLength(12)]],
      professionalCategory: ['', [Validators.maxLength(60)]],
      occupation: ['', [Validators.maxLength(100)]],
      company: ['', [Validators.maxLength(100)]],
      website: ['', [Validators.maxLength(200)]],
      linkedinUrl: ['', [Validators.maxLength(200)]],
      occupationType: ['PROFESSIONAL'],
      institution: ['', [Validators.maxLength(150)]],
      course: ['', [Validators.maxLength(150)]],
      graduationYear: ['', [Validators.min(1950), Validators.max(2100)]],
    });
    this.profileForm.get('occupationType')?.valueChanges.subscribe((value) => {
      this.occupationType.set(value === 'STUDENT' ? 'STUDENT' : 'PROFESSIONAL');
    });
    this.passwordForm = this.fb.group({
      currentPassword: ['', Validators.required],
      newPassword: ['', [Validators.required, Validators.minLength(6)]],
      confirmPassword: ['', Validators.required],
    });

    this.reelService.loadConfig().subscribe((config) => this.reelsEnabled.set(!!config?.enabled));

    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const posts = this.myPosts();
      const events = this.myEvents();
      if (!isTamil || (posts.length === 0 && events.length === 0)) {
        this.translatedReasons.set(new Map());
        return;
      }
      const fields: Record<string, string> = {};
      for (const post of posts) if (post.rejectionReason) fields[post.id] = post.rejectionReason;
      for (const evt of events) if (evt.rejectionReason) fields[evt.id] = evt.rejectionReason;
      if (Object.keys(fields).length === 0) return;
      this.isTranslatingReasons.set(true);
      this.translationService.translateFields(fields, 'ta')
        .pipe(finalize(() => this.isTranslatingReasons.set(false)))
        .subscribe((translated) => {
          if (this.language.languageVersion() !== version) return;
          this.translatedReasons.set(new Map(Object.entries(translated)));
        });
    });

    combineLatest([this.route.paramMap, this.route.queryParamMap])
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe(([params, query]) => {
        const id = params.get('userId');
        // 'personal'/'about'/'overview' were older tab ids — the "About" info
        // they held now lives permanently in the header, so all three just
        // fall back to the new default grid tab below.
        const rawTab = query.get('tab');
        const requested = rawTab as ProfileTabId | null;
        const allIds: ProfileTabId[] = ['media', 'reels', ...BASE_TAB_IDS, ...SELF_TAB_IDS];
        let tab: ProfileTabId = requested && allIds.includes(requested) ? requested : 'media';
        const idChanging = !!id && id !== this.userId();
        // Only self-only tabs can be clamped here — if `id` is changing the new
        // profile's isSelf isn't known yet, so loadProfile()'s own success
        // handler does the equivalent check once it is.
        if (!idChanging && !this.isTabAllowed(tab)) tab = 'media';
        if (idChanging) this.loadProfile(id!);
        this.tab.set(tab);
        if (this.state() === 'ready') this.ensureTabLoaded(tab);
      });
  }

  /**
   * Businesses/Jobs/Events/Saved/Settings operate on *your own* account
   * (Settings in particular changes real settings), so they must never render
   * while viewing someone else's profile — even if a `?tab=settings` link is
   * typed/shared directly for another member's id. Reels is a primary tab for
   * everyone (self and other viewers each get their own data source), but
   * stays unreachable by anyone — including via a deep link — while the
   * feature flag is off.
   */
  private isTabAllowed(t: ProfileTabId): boolean {
    if (t === 'reels') return this.reelsEnabled();
    return this.isSelf() || !SELF_TAB_IDS.includes(t);
  }

  // ── Loading ───────────────────────────────────────────────────────────
  retry(): void {
    const id = this.userId();
    if (id) this.loadProfile(id);
  }

  private loadProfile(id: string): void {
    this.inflight.forEach((s) => s.unsubscribe());
    this.inflight = [];
    this.userId.set(id);
    this.state.set('loading');
    this.profile.set(null);
    this.postList.set(emptyList<Post>());
    this.mediaList.set(emptyList<Post>());
    this.activityList.set(emptyList<ProfileActivity>());
    this.communityList.set(emptyList<ProfileCommunity>());
    this.otherReelsList.set(emptyCursorList<Reel>());
    this.menuOpen.set(false);
    this.followMenuOpen.set(false);
    this.editMode.set(false);

    this.inflight.push(this.users.getMemberProfile(id).subscribe({
      next: (p) => {
        this.profile.set(p);
        this.state.set('ready');
        if (p.isSelf) this.loadSelfFullProfile();
        else if (!this.isTabAllowed(this.tab())) { this.tab.set('media'); this.selectTab('media'); }
        this.ensureTabLoaded(this.tab());
      },
      error: (err) => this.state.set(err?.status === 404 || err?.status === 400 ? 'notfound' : 'error'),
    }));
  }

  /** Full editable self profile (email/phone/division ids/etc — the public MemberProfile deliberately omits these). */
  private loadSelfFullProfile(): void {
    this.users.getProfile().subscribe({
      next: (user) => { this.auth.currentUser.set(user); this.patchForm(user); },
      error: () => { const u = this.auth.currentUser(); if (u) this.patchForm(u); },
    });
  }

  private ensureTabLoaded(tab: ProfileTabId): void {
    if (tab === 'media' && !this.mediaList().loaded) this.loadMoreMedia();
    if (tab === 'reels' && !this.isSelf() && !this.otherReelsList().loaded) this.loadMoreOtherReels();
    if (tab === 'activity' && !this.activityList().loaded) this.loadMoreActivity();
    if (tab === 'communities' && !this.communityList().loaded) this.loadMoreCommunities();
    if (tab === 'communities' && this.isSelf() && !this.ownedCommunities().length) this.loadOwnedCommunities();
    if (tab === 'posts' && !this.isSelf() && !this.postList().loaded) this.loadMorePosts();
    if (!this.isSelf()) return;
    if (tab === 'posts' && !this.myPosts().length) this.loadMyPosts();
    if (tab === 'businesses' && !this.myBusinesses().length) this.loadMyBusinesses();
    if (tab === 'jobs' && !this.myJobs().length) this.loadMyJobs();
    if (tab === 'events' && !this.myEvents().length) this.loadMyEvents();
    if (tab === 'saved') this.loadSavedByFilter(this.savedFilter());
    if (tab === 'settings') this.loadNotificationPreferences();
  }

  /** Appends the next page to a list signal; a failed page just stops the spinner (button stays for retry). */
  private page<T>(
    list: ReturnType<typeof signal<PagedList<T>>>,
    fetch: (page: number) => Observable<{ data: T[]; hasMore: boolean }>,
  ): void {
    const id = this.userId();
    const cur = list();
    if (!id || cur.loading || !cur.hasMore) return;
    list.set({ ...cur, loading: true });
    this.inflight.push(fetch(cur.page + 1).subscribe({
      next: (r) => {
        if (this.userId() !== id) return; // navigated to another profile meanwhile
        list.set({ items: [...cur.items, ...r.data], page: cur.page + 1, hasMore: r.hasMore, loading: false, loaded: true });
      },
      error: () => list.set({ ...list(), loading: false, loaded: true }),
    }));
  }

  private asPage<T>(r: { data: T[]; page: number; totalPages: number }) {
    return { data: r.data, hasMore: r.page < r.totalPages };
  }

  loadMorePosts(): void {
    const id = this.userId();
    if (!id || this.postList().loaded) return;
    this.page(this.postList, (p) => this.fetchPosts(id, p, false));
  }

  loadMoreMedia(): void {
    const id = this.userId();
    if (!id) return;
    this.page(this.mediaList, (p) => this.fetchPosts(id, p, true));
  }

  private fetchPosts(id: string, page: number, mediaOnly: boolean) {
    const params: Record<string, unknown> = { userId: id, page, limit: mediaOnly ? 18 : 10 };
    if (mediaOnly) params['hasMedia'] = 'true';
    return this.posts.getPosts(undefined, params).pipe(map((r) => this.asPage(r)));
  }

  loadMoreActivity(): void {
    const id = this.userId();
    if (!id || this.activityList().loaded) return;
    this.page(this.activityList, (p) => this.users.getMemberActivity(id, p));
  }

  loadMoreCommunities(): void {
    const id = this.userId();
    if (!id) return;
    this.page(this.communityList, (p) => this.users.getMemberCommunities(id, p).pipe(map((r) => this.asPage(r))));
  }

  loadMoreOtherReels(): void {
    const id = this.userId();
    const cur = this.otherReelsList();
    if (!id || cur.loading || !cur.hasMore) return;
    this.otherReelsList.set({ ...cur, loading: true });
    this.inflight.push(this.reelService.search({ userId: id, cursor: cur.cursor }).subscribe({
      next: (r) => {
        if (this.userId() !== id) return;
        this.otherReelsList.set({ items: [...cur.items, ...r.data], cursor: r.nextCursor, hasMore: !!r.nextCursor, loading: false, loaded: true });
      },
      error: () => this.otherReelsList.set({ ...this.otherReelsList(), loading: false, loaded: true }),
    }));
  }

  // ── Tabs ──────────────────────────────────────────────────────────────
  selectTab(tab: ProfileTabId): void {
    this.router.navigate([], { relativeTo: this.route, queryParams: { tab: tab === 'media' ? null : tab }, queryParamsHandling: 'merge' });
  }

  onTabKey(event: KeyboardEvent, index: number): void {
    const ids = this.tabIds();
    const dir = event.key === 'ArrowRight' ? 1 : event.key === 'ArrowLeft' ? -1 : 0;
    if (!dir) return;
    event.preventDefault();
    const next = ids[(index + dir + ids.length) % ids.length];
    this.selectTab(next);
    queueMicrotask(() => document.getElementById(`pp-tab-${next}`)?.focus());
  }

  /** Instagram-style "Edit profile": flips the header's bio block into edit mode in place (no tab navigation — the bio is always visible under the header now). */
  editProfile(): void {
    this.editMode.set(true);
  }

  // ── Actions ───────────────────────────────────────────────────────────
  message(): void {
    const p = this.profile();
    if (!p || this.starting()) return;
    this.starting.set(true);
    this.chat.startConversation(p.id, 'direct').subscribe({
      next: (conv) => { this.starting.set(false); this.router.navigate(['/user/messages', conv.id]); },
      error: (err) => {
        this.starting.set(false);
        this.toast.error(err?.error?.code === 'CHAT_DISABLED' ? 'messages.chatDisabled' : 'messages.startFailed');
      },
    });
  }

  async shareProfile(): Promise<void> {
    const p = this.profile();
    if (!p) return;
    const url = `${window.location.origin}/profile/${p.id}`;
    if (!(await this.share.shareNative(url, p.displayName))) this.share.copyLink(url);
    this.menuOpen.set(false);
  }

  /** NONE -> follow immediately; ACCEPTED/PENDING -> open the small Unfollow/Cancel menu instead. */
  onFollowClick(): void {
    const p = this.profile();
    if (!p || this.followBusy()) return;
    if ((p.followStatus ?? 'NONE') === 'NONE') this.follow();
    else this.followMenuOpen.set(!this.followMenuOpen());
  }

  follow(): void {
    const p = this.profile();
    if (!p || this.followBusy()) return;
    this.followBusy.set(true);
    this.users.followMember(p.id).subscribe({
      next: (r) => {
        this.followBusy.set(false);
        this.profile.set({
          ...p, followStatus: r.followStatus, isFollowing: r.followStatus === 'ACCEPTED',
          stats: p.stats ? { ...p.stats, followers: r.followers, following: r.following } : p.stats,
        });
        this.toast.success(r.followStatus === 'PENDING' ? 'profile.public.follow.requestSent' : 'profile.public.follow.nowFollowing');
      },
      error: () => { this.followBusy.set(false); this.toast.error('profile.public.actionFailed'); },
    });
  }

  /** Unfollow (if accepted) or cancel my own pending request — same endpoint, same direction. */
  unfollowOrCancel(): void {
    const p = this.profile();
    if (!p || this.followBusy()) return;
    this.followBusy.set(true);
    this.followMenuOpen.set(false);
    this.users.unfollowMember(p.id).subscribe({
      next: (r) => {
        this.followBusy.set(false);
        this.profile.set({
          ...p, followStatus: 'NONE', isFollowing: false,
          stats: p.stats ? { ...p.stats, followers: r.followers, following: r.following } : p.stats,
        });
        this.toast.success('profile.public.follow.unfollowed');
      },
      error: () => { this.followBusy.set(false); this.toast.error('profile.public.actionFailed'); },
    });
  }

  toggleBlock(): void {
    const p = this.profile();
    if (!p || p.isSelf || this.blockBusy()) return;
    const blocking = !p.isBlockedByMe;
    this.blockBusy.set(true);
    const call = blocking ? this.users.blockMember(p.id) : this.users.unblockMember(p.id);
    call.subscribe({
      next: () => {
        this.blockBusy.set(false);
        this.menuOpen.set(false);
        if (blocking) {
          // A blocked profile is hidden from both sides, so leave it instead of showing stale data.
          this.toast.success('profile.public.blocked');
          this.router.navigate(['/user/messages']);
        } else {
          this.profile.set({ ...p, isBlockedByMe: false });
          this.toast.success('profile.public.unblocked');
        }
      },
      error: () => { this.blockBusy.set(false); this.toast.error('profile.public.actionFailed'); },
    });
  }

  toggleLike(post: Post): void {
    const was = !!post.isLiked;
    const apply = (liked: boolean) => {
      const bump = (s: ReturnType<typeof signal<PagedList<Post>>>) =>
        s.update((l) => ({
          ...l,
          items: l.items.map((p) => p.id !== post.id ? p : {
            ...p, isLiked: liked,
            _count: { comments: p._count?.comments ?? 0, likes: Math.max(0, (p._count?.likes ?? 0) + (liked ? 1 : -1)) },
          }),
        }));
      bump(this.postList);
      bump(this.mediaList);
    };
    apply(!was);
    (was ? this.posts.unlikePost(post.id) : this.posts.likePost(post.id)).subscribe({ error: () => apply(was) });
  }

  openViewer(images: string[], index: number): void {
    this.viewerImages.set(images);
    this.viewerIndex.set(index);
    this.viewerOpen.set(true);
  }

  postThumb(p: Post): string | null {
    return p.images?.[0] ?? null;
  }

  websiteHref(url: string): string {
    return /^https?:\/\//i.test(url) ? url : `https://${url}`;
  }

  websiteLabel(url: string): string {
    return url.replace(/^https?:\/\//i, '').replace(/\/$/, '');
  }

  // ════════════════════════════════════════════════════════════════════
  // Everything below is self-only — ported from the old /user/profile page.
  // ════════════════════════════════════════════════════════════════════

  private patchForm(u: User): void {
    this.profileForm.patchValue({
      displayName: u.displayName,
      email: u.email,
      phoneNo: u.phoneNo || '',
      whatsappNo: u.whatsappNo || '',
      bio: u.bio || '',
      pincode: u.pincode || '',
      professionalCategory: u.professionalCategory || '',
      occupation: u.occupation || '',
      company: u.company || '',
      website: u.website || '',
      linkedinUrl: u.linkedinUrl || '',
      occupationType: u.occupationType || 'PROFESSIONAL',
      institution: u.institution || '',
      course: u.course || '',
      graduationYear: u.graduationYear ?? '',
    });
    this.patchLocation(u);
  }

  /**
   * Restores the Country/State/City dropdowns from the stored ids alone
   * (countryId/cityId + stateChain, all returned by getProfile()) — mirrors
   * business-form-modal.component.ts's applyEditFormData(). Every setValue()
   * below is silent so it doesn't re-fire onDivision1Change() (which, for
   * real user input, correctly clears division2Id/cityId as a side effect —
   * that would wipe out the City field this same function just set).
   */
  private patchLocation(u: User): void {
    const silent = { emitEvent: false, emitViewToModelChange: false };
    this.resetDivisionState();
    const countryId = u.countryId ?? null;
    if (countryId) {
      this.profileForm.get('countryId')?.setValue(countryId, silent);
      this.geographyService.getCountryConfig(countryId).subscribe({
        next: (config) => {
          this.countryConfig.set(config);
          this.applyPincodeValidators();
          if (config.divisionLevels.length === 0) return;

          const chain = u.stateChain ?? [];
          this.division1Loading.set(true);
          this.geographyService.getDivisions(countryId).subscribe({
            next: (divisions) => {
              this.division1Options.set(divisions);
              this.division1Loading.set(false);
              const lvl1 = chain[0];
              if (!lvl1) return;
              this.profileForm.get('division1Id')?.setValue(lvl1.id, silent);
              this.selectedDivision1Name.set(lvl1.name);
              if (config.divisionLevels.length < 2) return;

              this.division2Loading.set(true);
              this.geographyService.getDivisions(countryId, lvl1.id).subscribe({
                next: (divisions2) => {
                  this.division2Options.set(divisions2);
                  this.division2Loading.set(false);
                  const lvl2 = chain[1];
                  if (!lvl2) return;
                  this.profileForm.get('division2Id')?.setValue(lvl2.id, silent);
                  this.selectedDivision2Name.set(lvl2.name);
                },
                error: () => {
                  this.division2Loading.set(false);
                  this.toast.error('user.profile.toast.failedLoadCountryAddressDetails');
                },
              });
            },
            error: () => {
              this.division1Loading.set(false);
              this.toast.error('user.profile.toast.failedLoadCountryAddressDetails');
            },
          });
        },
        error: () => this.toast.error('user.profile.toast.failedLoadCountryAddressDetails'),
      });
    } else {
      this.applyPincodeValidators();
    }

    const cityId = u.cityId ?? null;
    if (cityId) {
      const cityName = u.location ?? null;
      this.profileForm.get('cityId')?.setValue(cityId, silent);
      this.selectedCityName.set(cityName);
      this.selectedCityOption.set({ value: cityId, label: cityName ?? '' });
      if (cityName) this.cityNameCache.set(cityId, cityName);
    }
  }

  private getLeafDivisionId(): number | null {
    const levels = this.adminLevels().length;
    if (levels >= 2) { const v = this.profileForm.get('division2Id')?.value; return v ? Number(v) : null; }
    if (levels === 1) { const v = this.profileForm.get('division1Id')?.value; return v ? Number(v) : null; }
    return null;
  }

  private applyPincodeValidators(): void {
    const postal = this.countryConfig()?.postalCode;
    const validators: ValidatorFn[] = [Validators.maxLength(12), postalCodeValidator(postal?.regex ?? null)];
    const ctrl = this.profileForm.get('pincode');
    ctrl?.setValidators(validators);
    ctrl?.updateValueAndValidity({ emitEvent: false });
  }

  private resetDivisionState(): void {
    this.countryConfig.set(null);
    this.division1Options.set([]);
    this.division2Options.set([]);
    this.selectedDivision1Name.set(null);
    this.selectedDivision2Name.set(null);
    this.selectedCityOption.set(null);
    this.selectedCityName.set(null);
    const silent = { emitEvent: false, emitViewToModelChange: false };
    this.profileForm.get('division1Id')?.setValue(null, silent);
    this.profileForm.get('division2Id')?.setValue(null, silent);
    this.profileForm.get('cityId')?.setValue(null, silent);
  }

  onDivision1Change(divisionId: any): void {
    this.profileForm.get('division2Id')?.setValue(null);
    this.profileForm.get('cityId')?.setValue(null);
    this.division2Options.set([]);
    this.selectedDivision2Name.set(null);
    this.selectedCityOption.set(null);
    this.selectedCityName.set(null);

    const id = divisionId ? Number(divisionId) : null;
    this.selectedDivision1Name.set(id ? (this.division1Options().find(d => d.id === id)?.name ?? null) : null);

    const countryId = this.profileForm.get('countryId')?.value ? Number(this.profileForm.get('countryId')?.value) : null;
    if (id && countryId && this.adminLevels().length >= 2) {
      this.division2Loading.set(true);
      this.geographyService.getDivisions(countryId, id).subscribe({
        next: divisions => { this.division2Options.set(divisions); this.division2Loading.set(false); },
        error: () => this.division2Loading.set(false),
      });
    }
  }

  onDivision2Change(divisionId: any): void {
    this.profileForm.get('cityId')?.setValue(null);
    this.selectedCityOption.set(null);
    this.selectedCityName.set(null);
    const id = divisionId ? Number(divisionId) : null;
    this.selectedDivision2Name.set(id ? (this.division2Options().find(d => d.id === id)?.name ?? null) : null);
  }

  onCityChange(cityId: any): void {
    const id = cityId ? Number(cityId) : null;
    const name = id ? (this.cityNameCache.get(id) ?? null) : null;
    this.selectedCityName.set(name);
    this.selectedCityOption.set(id ? { value: id, label: name ?? '' } : null);
  }

  toggleEdit(): void {
    this.editMode.update(v => !v);
    if (!this.editMode()) { const u = this.auth.currentUser(); if (u) this.patchForm(u); }
  }

  cancelEdit(): void { this.editMode.set(false); const u = this.auth.currentUser(); if (u) this.patchForm(u); }

  onAvatarChange(files: File[]): void { this.avatarFile.set(files[0] ?? null); }

  onAvatarInputChange(event: Event): void {
    const file = (event.target as HTMLInputElement).files?.[0];
    if (file) this.onAvatarChange([file]);
  }

  addInterest(): void {
    const val = this.newInterest().trim();
    if (!val) return;
    const u = this.auth.currentUser();
    if (u) this.auth.currentUser.set({ ...u, interests: [...u.interests, val] });
    this.newInterest.set('');
  }

  removeInterest(i: number): void {
    const u = this.auth.currentUser();
    if (u) this.auth.currentUser.set({ ...u, interests: u.interests.filter((_, idx) => idx !== i) });
  }

  onInterestInput(e: Event): void { this.newInterest.set((e.target as HTMLInputElement).value); }
  onInterestKeydown(e: KeyboardEvent): void { if (e.key === 'Enter') { e.preventDefault(); this.addInterest(); } }

  saveProfile(): void {
    if (this.profileForm.invalid) return;
    const current = this.auth.currentUser();
    this.savingProfile.set(true);
    const data: Record<string, any> = { ...this.profileForm.getRawValue(), interests: current?.interests ?? [] };
    if (current?.email || !data['email']) delete data['email'];
    // Phone and country are fixed at registration and shown read-only in
    // the edit form — never resend them (the backend also rejects any
    // attempt to change either once set).
    delete data['phoneNo'];
    delete data['countryId'];

    // division1Id/division2Id are UI-only — the backend only wants the
    // resolved leaf division as stateId (mirrors business-form-modal's
    // submitBusiness()). State/city are optional here, so omit rather than
    // send null (the DTO's fields are optional, not nullable).
    data['stateId'] = this.getLeafDivisionId() ?? undefined;
    delete data['division1Id'];
    delete data['division2Id'];
    (['stateId', 'cityId'] as const).forEach((k) => {
      if (data[k] === null || data[k] === undefined) delete data[k];
    });

    this.users.updateProfile(data, this.avatarFile() ?? undefined).subscribe({
      next: (user) => {
        this.auth.currentUser.set(user);
        const p = this.profile();
        if (p) {
          this.profile.set({
            ...p, displayName: user.displayName, avatar: user.avatar, bio: user.bio,
            occupation: user.occupation, company: user.company, professionalCategory: user.professionalCategory,
            website: user.website, linkedinUrl: user.linkedinUrl, institution: user.institution,
            course: user.course, graduationYear: user.graduationYear, interests: user.interests,
            city: user.location, state: user.state, country: user.country,
          });
        }
        this.editMode.set(false); this.avatarFile.set(null);
        this.toast.success('user.profile.toast.profileUpdatedSuccessfully'); this.savingProfile.set(false);
      },
      error: () => { this.toast.error('user.profile.toast.failedUpdateProfile'); this.savingProfile.set(false); },
    });
  }

  togglePasswordSection(): void { this.showPasswordSection.update(v => !v); this.passwordForm.reset(); }

  changePassword(): void {
    if (this.passwordForm.invalid) return;
    const { newPassword, confirmPassword } = this.passwordForm.value;
    if (newPassword !== confirmPassword) { this.toast.error('user.profile.toast.passwordsDoNotMatch'); return; }
    this.changingPassword.set(true);
    this.users.updateProfile({ password: newPassword }).subscribe({
      next: () => { this.toast.success('user.profile.toast.passwordChangedSuccessfully'); this.showPasswordSection.set(false); this.passwordForm.reset(); this.changingPassword.set(false); },
      error: () => { this.toast.error('user.profile.toast.failedChangePassword'); this.changingPassword.set(false); },
    });
  }

  // ── Businesses ───────────────────────────────────────────────────────
  loadMyBusinesses(): void {
    this.loadingBusinesses.set(true);
    this.businessService.getMyBusinesses({ page: 1, limit: 50 }).subscribe({
      next: (r) => { this.myBusinesses.set(r.data); this.loadingBusinesses.set(false); },
      error: () => this.loadingBusinesses.set(false),
    });
  }

  openDeleteBusiness(biz: Business): void { this.businessToDelete.set(biz); this.showDeleteBusinessModal.set(true); }
  closeDeleteBusinessModal(): void { this.showDeleteBusinessModal.set(false); this.businessToDelete.set(null); }
  onBusinessDeleted(id: string): void { this.myBusinesses.update(l => l.filter(b => b.id !== id)); }
  openAddBusiness(): void { this.editBusinessId.set(null); this.showBusinessModal.set(true); }
  openEditBusiness(id: string): void { this.editBusinessId.set(id); this.showBusinessModal.set(true); }
  closeBusinessModal(): void { this.showBusinessModal.set(false); this.editBusinessId.set(null); }
  onBusinessSaved(biz: Business): void {
    const exists = this.myBusinesses().some(b => b.id === biz.id);
    this.myBusinesses.update(list => exists ? list.map(b => b.id === biz.id ? biz : b) : [biz, ...list]);
  }

  // ── Communities (owned — a separate list from the membership grid above) ──
  loadOwnedCommunities(): void {
    this.loadingOwnedCommunities.set(true);
    this.communityService.getMyCreatedCommunities({ page: 1, limit: 50 }).subscribe({
      next: (r) => { this.ownedCommunities.set(r.data); this.loadingOwnedCommunities.set(false); },
      error: () => this.loadingOwnedCommunities.set(false),
    });
  }

  openDeleteCommunity(community: Community): void { this.communityToDelete.set(community); this.showDeleteCommunityModal.set(true); }
  closeDeleteCommunityModal(): void { this.showDeleteCommunityModal.set(false); this.communityToDelete.set(null); }
  onCommunityDeleted(id: string): void { this.ownedCommunities.update(l => l.filter(c => c.id !== id)); }
  openAddCommunity(): void { this.editCommunityId.set(null); this.showCommunityModal.set(true); }
  openEditCommunity(id: string): void { this.editCommunityId.set(id); this.showCommunityModal.set(true); }
  closeCommunityModal(): void { this.showCommunityModal.set(false); this.editCommunityId.set(null); }
  onCommunitySaved(community: Community): void {
    const exists = this.ownedCommunities().some(c => c.id === community.id);
    this.ownedCommunities.update(list => exists ? list.map(c => c.id === community.id ? community : c) : [community, ...list]);
  }

  // ── Jobs ─────────────────────────────────────────────────────────────
  loadMyJobs(): void {
    this.loadingJobs.set(true);
    this.jobService.getJobs().subscribe({
      next: (r) => { this.myJobs.set(r.data.filter(j => j.userId === this.userId())); this.loadingJobs.set(false); },
      error: () => this.loadingJobs.set(false),
    });
  }

  deleteJob(id: string): void {
    if (!confirm(this.translate.instant('user.profile.confirmDeleteJob'))) return;
    this.deletingJobId.set(id);
    this.jobService.deleteJob(id).subscribe({
      next: () => { this.myJobs.update(l => l.filter(j => j.id !== id)); this.toast.success('user.profile.toast.jobDeleted'); this.deletingJobId.set(null); },
      error: () => { this.toast.error('user.profile.toast.failedDeleteJob'); this.deletingJobId.set(null); },
    });
  }

  /** Fallback avatar for a job with no company logo/image — same hash-based
   * palette as the main Jobs page's getAvatarColor(), so the two read as
   * the same visual system. */
  getJobAvatarColor(job: Job): string {
    const colors = ['#F59E0B', '#10B981', '#3B82F6', '#8B5CF6', '#F97316', '#06B6D4', '#EC4899', '#6366F1'];
    const name = job.companyName ?? job.user?.userName ?? job.id ?? '';
    let hash = 0;
    for (let i = 0; i < name.length; i++) hash = name.charCodeAt(i) + ((hash << 5) - hash);
    return colors[Math.abs(hash) % colors.length];
  }

  getJobInitials(job: Job): string {
    const name = job.companyName ?? job.user?.displayName ?? job.user?.userName ?? '?';
    return name.split(' ').map((n: string) => n[0]).slice(0, 2).join('').toUpperCase();
  }

  // ── Posts (self: full status + delete; richer than the public post list) ──
  loadMyPosts(): void {
    this.loadingMyPosts.set(true);
    this.posts.getMyPosts({ page: 1, limit: 50 }).subscribe({
      next: (r) => { this.myPosts.set(r.data); this.loadingMyPosts.set(false); },
      error: () => this.loadingMyPosts.set(false),
    });
  }

  deletePost(id: string): void {
    if (!confirm(this.translate.instant('user.profile.confirmDeletePost'))) return;
    this.deletingPostId.set(id);
    this.posts.deletePost(id).subscribe({
      next: () => { this.myPosts.update(l => l.filter(p => p.id !== id)); this.toast.success('user.profile.toast.postDeleted'); this.deletingPostId.set(null); },
      error: () => { this.toast.error('user.profile.toast.failedDeletePost'); this.deletingPostId.set(null); },
    });
  }

  // ── Events ───────────────────────────────────────────────────────────
  loadMyEvents(): void {
    this.loadingEvents.set(true);
    this.eventService.getMyEvents({ page: 1, limit: 50 }).subscribe({
      next: (r) => { this.myEvents.set(r.data); this.loadingEvents.set(false); },
      error: () => this.loadingEvents.set(false),
    });
  }

  deleteEvent(id: string): void {
    if (!confirm(this.translate.instant('user.profile.confirmDeleteEvent'))) return;
    this.deletingEventId.set(id);
    this.eventService.deleteEvent(id).subscribe({
      next: () => { this.myEvents.update(l => l.filter(e => e.id !== id)); this.toast.success('user.profile.toast.eventDeleted'); this.deletingEventId.set(null); },
      error: () => { this.toast.error('user.profile.toast.failedDeleteEvent'); this.deletingEventId.set(null); },
    });
  }

  // ── Row-click navigation ─────────────────────────────────────────────
  goToCommunity(id: string): void { this.router.navigate(['/user/community', id]); }
  goToBusiness(id: string): void { this.router.navigate(['/user/business', id]); }
  goToJob(id: string): void { this.router.navigate(['/user/jobs', id]); }
  goToEvent(id: string): void { this.router.navigate(['/user/events'], { queryParams: { eventId: id } }); }
  goToAddJob(): void { this.router.navigate(['/user/jobs'], { queryParams: { openAdd: 1 } }); }
  goToAddEvent(): void { this.router.navigate(['/user/events'], { queryParams: { openAdd: 1 } }); }

  // ── Saved items ──────────────────────────────────────────────────────
  setSavedFilter(filter: 'jobs' | 'business' | 'posts' | 'events' | 'reels'): void {
    this.savedFilter.set(filter);
    this.loadSavedByFilter(filter);
  }

  private loadSavedByFilter(filter: 'jobs' | 'business' | 'posts' | 'events' | 'reels'): void {
    if (filter === 'jobs' && !this.savedJobs().length) this.loadSavedJobs();
    if (filter === 'business' && !this.savedBusinesses().length) this.loadSavedBusinesses();
    if (filter === 'posts' && !this.savedPosts().length) this.loadSavedPosts();
    if (filter === 'events' && !this.savedEvents().length) this.loadSavedEvents();
  }

  loadSavedJobs(): void {
    this.loadingSavedJobs.set(true);
    this.jobService.getSavedJobs({ page: 1, limit: 50 }).subscribe({
      next: (r) => { this.savedJobs.set(r.data); this.loadingSavedJobs.set(false); },
      error: () => this.loadingSavedJobs.set(false),
    });
  }

  loadSavedBusinesses(): void {
    this.loadingSavedBusinesses.set(true);
    this.businessService.getSavedBusinesses({ page: 1, limit: 50 }).subscribe({
      next: (r) => { this.savedBusinesses.set(r.data); this.loadingSavedBusinesses.set(false); },
      error: () => this.loadingSavedBusinesses.set(false),
    });
  }

  loadSavedPosts(): void {
    this.loadingSavedPosts.set(true);
    this.posts.getSavedPosts({ page: 1, limit: 50 }).subscribe({
      next: (r) => { this.savedPosts.set(r.data); this.loadingSavedPosts.set(false); },
      error: () => this.loadingSavedPosts.set(false),
    });
  }

  loadSavedEvents(): void {
    this.loadingSavedEvents.set(true);
    this.eventService.getSavedEvents({ page: 1, limit: 50 }).subscribe({
      next: (r) => { this.savedEvents.set(r.data); this.loadingSavedEvents.set(false); },
      error: () => this.loadingSavedEvents.set(false),
    });
  }

  onSavedJobUnsaved(saved: boolean, id: string): void { if (!saved) this.savedJobs.update(l => l.filter(j => j.id !== id)); }
  onSavedBusinessUnsaved(saved: boolean, id: string): void { if (!saved) this.savedBusinesses.update(l => l.filter(b => b.id !== id)); }
  onSavedPostUnsaved(saved: boolean, id: string): void { if (!saved) this.savedPosts.update(l => l.filter(p => p.id !== id)); }
  onSavedEventUnsaved(saved: boolean, id: string): void { if (!saved) this.savedEvents.update(l => l.filter(e => e.id !== id)); }

  // ── Settings: notification prefs, chat/privacy toggles, blocked members, delete account ──
  loadNotificationPreferences(): void {
    this.loadBlockedMembers();
    this.preferencesLoading.set(true);
    this.notificationService.getPreferences().subscribe({
      next: (prefs) => {
        this.mutedTypes.set(new Set(prefs.mutedTypes));
        this.emailDigestEnabled.set(prefs.emailDigestEnabled);
        this.preferencesLoading.set(false);
      },
      error: () => this.preferencesLoading.set(false),
    });
  }

  notificationTypeLabelFor(type: NotificationType): string { return notificationTypeLabel(type); }
  isNotificationTypeEnabled(type: NotificationType): boolean { return !this.mutedTypes().has(type); }

  toggleNotificationType(type: NotificationType): void {
    const next = new Set(this.mutedTypes());
    if (next.has(type)) next.delete(type);
    else next.add(type);
    this.mutedTypes.set(next);
    this.notificationService.updatePreferences({ mutedTypes: Array.from(next) }).subscribe({ error: () => {} });
  }

  toggleEmailDigest(): void {
    const next = !this.emailDigestEnabled();
    this.emailDigestEnabled.set(next);
    this.notificationService.updatePreferences({ emailDigestEnabled: next }).subscribe({ error: () => {} });
  }

  loadBlockedMembers(): void {
    this.users.getBlockedMembers().subscribe({ next: (list) => this.blockedMembers.set(list), error: () => {} });
  }

  unblockMember(member: BlockedMember): void {
    this.users.unblockMember(member.id).subscribe({
      next: () => { this.blockedMembers.update((list) => list.filter((m) => m.id !== member.id)); this.toast.success('shared.block.unblocked'); },
      error: () => this.toast.error('shared.block.failed'),
    });
  }

  deleteAccount(): void {
    if (this.deleteConfirmText() !== 'DELETE' || this.deletingAccount()) return;
    this.deletingAccount.set(true);
    this.users.deleteOwnAccount().pipe(finalize(() => this.deletingAccount.set(false))).subscribe({
      next: () => {
        this.toast.success('user.profile.deleteAccount.deleted');
        this.auth.logout();
        this.router.navigate(['/landing']);
      },
      error: () => this.toast.error('user.profile.deleteAccount.failed'),
    });
  }

  toggleSelfChatAllowed(): void {
    const prev = this.selfChatAllowed();
    const apply = (v: boolean) => {
      const u = this.auth.currentUser();
      if (u) this.auth.currentUser.set({ ...u, chatAllowed: v });
    };
    apply(!prev);
    this.users.setChatAllowed(!prev).subscribe({ error: () => { apply(prev); this.toast.error('user.profile.chatAllowed.failed'); } });
  }

  togglePrivateAccount(): void {
    const p = this.profile();
    if (!p) return;
    const prev = !!p.isPrivate;
    this.profile.set({ ...p, isPrivate: !prev });
    this.users.setPrivateAccount(!prev).subscribe({
      error: () => { this.profile.set({ ...p, isPrivate: prev }); this.toast.error('user.profile.privateAccount.failed'); },
    });
  }
}
