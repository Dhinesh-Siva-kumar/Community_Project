import { Component, OnInit, inject, signal, computed, effect } from '@angular/core';
import { CommonModule, DatePipe } from '@angular/common';
import { ReactiveFormsModule, FormsModule, FormBuilder, FormGroup, Validators, AbstractControl, ValidationErrors, ValidatorFn } from '@angular/forms';
import { ActivatedRoute, Router } from '@angular/router';
import { Observable, of } from 'rxjs';
import { map } from 'rxjs/operators';
import { UserService } from '../../../core/services/user.service';
import { AuthService } from '../../../core/services/auth.service';
import { BusinessService } from '../../../core/services/business.service';
import { CommunityService } from '../../../core/services/community.service';
import { JobService } from '../../../core/services/job.service';
import { PostService } from '../../../core/services/post.service';
import { EventService } from '../../../core/services/event.service';
import { ToastService } from '../../../core/services/toast.service';
import { GeographyService } from '../../../core/services/geography.service';
import { NotificationService } from '../../../core/services/notification.service';
import { User, Business, Community, Job, Post, Event as CommunityEvent, CountryAddressConfig, Division, NotificationType, ALL_NOTIFICATION_TYPES, BlockedMember } from '../../../core/models';
import { notificationTypeLabel } from '../../../shared/utils/notification-display';
import { ToggleComponent } from '../../../shared/components/toggle/toggle.component';
import { MyReelsComponent } from '../reels/my-reels/my-reels.component';
import { ReelService } from '../../../core/services/reel.service';
import { SearchableSelectComponent, SelectOption } from '../../../shared/components/searchable-select/searchable-select.component';
import { ProfileHeaderComponent } from '../../../shared/components/profile-header/profile-header.component';
import { ProfileTabsComponent, ProfileTab } from '../../../shared/components/profile-tabs/profile-tabs.component';
import { ProfileInfoCardComponent } from '../../../shared/components/profile-info-card/profile-info-card.component';
import { ProfileProgressComponent } from '../../../shared/components/profile-progress/profile-progress.component';
import { BusinessFormModalComponent } from '../../../shared/components/business-form-modal/business-form-modal.component';
import { BusinessDeleteModalComponent } from '../../../shared/components/business-delete-modal/business-delete-modal.component';
import { CommunityFormModalComponent } from '../../../shared/components/community-form-modal/community-form-modal.component';
import { CommunityDeleteModalComponent } from '../../../shared/components/community-delete-modal/community-delete-modal.component';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { EnumLabelPipe } from '../../../shared/pipes/enum-label.pipe';
import { ScrollLockDirective } from '../../../shared/directives/scroll-lock.directive';
import { PostVideoComponent } from '../../../shared/components/post-video/post-video.component';
import { SaveButtonComponent } from '../../../shared/components/save-button/save-button.component';
import { LanguageService } from '../../../core/services/language.service';
import { TranslationService } from '../../../core/services/translation.service';
import { finalize } from 'rxjs/operators';
import { toProfileCompletionView } from '../../../shared/utils/profile-completion';

/** Country-aware postal code validator — mirrors business-form-modal.component.ts's. */
function postalCodeValidator(regex: string | null): ValidatorFn {
  return (c: AbstractControl): ValidationErrors | null => {
    const v = ((c.value as string) ?? '').trim();
    if (!v || !regex) return null;
    try { return new RegExp(regex).test(v) ? null : { postalFormat: true }; }
    catch { return null; }
  };
}

@Component({
  selector: 'app-user-profile',
  standalone: true,
  imports: [PostVideoComponent, 
    CommonModule, ReactiveFormsModule, FormsModule, DatePipe,
    SearchableSelectComponent,
    ProfileHeaderComponent, ProfileTabsComponent, ProfileInfoCardComponent, ProfileProgressComponent,
    BusinessFormModalComponent, BusinessDeleteModalComponent,
    CommunityFormModalComponent, CommunityDeleteModalComponent,
    ImageUrlPipe, TranslatePipe, EnumLabelPipe, ScrollLockDirective, SaveButtonComponent, ToggleComponent, MyReelsComponent],
  templateUrl: './profile.component.html',
  styleUrls: ['./profile.component.scss'],
})
export class UserProfileComponent implements OnInit {
  private userService = inject(UserService);
  private authService = inject(AuthService);
  private businessService = inject(BusinessService);
  private communityService = inject(CommunityService);
  private jobService = inject(JobService);
  private postService = inject(PostService);
  private eventService = inject(EventService);
  private toast = inject(ToastService);
  private translate = inject(TranslateService);
  private fb = inject(FormBuilder);
  private route = inject(ActivatedRoute);
  private router = inject(Router);
  private geographyService = inject(GeographyService);
  language = inject(LanguageService);
  private translationService = inject(TranslationService);
  private notificationService = inject(NotificationService);

  isTranslatingReasons = signal(false);
  private translatedReasons = signal<Map<string, string>>(new Map());

  constructor() {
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
  }

  /** Read path templates use instead of a raw `post.rejectionReason`/`event.rejectionReason`. */
  displayRejectionReason(item: { id: string; rejectionReason?: string | null }): string | undefined {
    return this.translatedReasons().get(item.id) ?? item.rejectionReason ?? undefined;
  }

  user = signal<User | null>(null);
  loading = signal(true);
  saving = signal(false);
  activeTab = signal('personal');
  editMode = signal(false);

  myBusinesses = signal<Business[]>([]);
  showBusinessModal = signal(false);
  editBusinessId    = signal<string | null>(null);
  myCommunities = signal<Community[]>([]);
  showCommunityModal = signal(false);
  editCommunityId    = signal<string | null>(null);
  myJobs = signal<Job[]>([]);
  myPosts = signal<Post[]>([]);
  myEvents = signal<CommunityEvent[]>([]);
  loadingBusinesses = signal(false);
  loadingCommunities = signal(false);
  loadingJobs = signal(false);
  loadingPosts = signal(false);
  loadingEvents = signal(false);

  savedFilter = signal<'jobs' | 'business' | 'posts' | 'events' | 'reels'>('jobs');
  /** Reels tab + saved chip only exist while the server has the feature on. */
  reelsEnabled = signal(false);
  private reelService = inject(ReelService);
  savedJobs = signal<Job[]>([]);
  savedBusinesses = signal<Business[]>([]);
  savedPosts = signal<Post[]>([]);
  savedEvents = signal<CommunityEvent[]>([]);
  loadingSavedJobs = signal(false);
  loadingSavedBusinesses = signal(false);
  loadingSavedPosts = signal(false);
  loadingSavedEvents = signal(false);
  showDeleteBusinessModal = signal(false);
  businessToDelete = signal<Business | null>(null);
  showDeleteCommunityModal = signal(false);
  communityToDelete = signal<Community | null>(null);
  deletingJobId = signal<string | null>(null);
  deletingPostId = signal<string | null>(null);
  deletingEventId = signal<string | null>(null);

  avatarFile = signal<File | null>(null);
  newInterest = signal('');

  // ── Country-aware address hierarchy (Country → State/District → City) ──
  // Country itself is fixed at registration and shown read-only; only the
  // State/District → City levels beneath it are editable here.
  countryConfig = signal<CountryAddressConfig | null>(null);
  adminLevels   = computed(() => this.countryConfig()?.divisionLevels ?? []);

  division1Options = signal<Division[]>([]);
  division2Options = signal<Division[]>([]);
  division1Loading = signal(false);
  division2Loading = signal(false);

  division1SelectOptions = computed<SelectOption[]>(() => this.division1Options().map(d => ({ value: d.id, label: d.name })));
  division2SelectOptions = computed<SelectOption[]>(() => this.division2Options().map(d => ({ value: d.id, label: d.name })));

  selectedDivision1Name = signal<string | null>(null);
  selectedDivision2Name = signal<string | null>(null);
  selectedCityOption    = signal<SelectOption | null>(null);
  selectedCityName      = signal<string | null>(null);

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

  profileForm!: FormGroup;
  passwordForm!: FormGroup;

  /** Mirrors profileForm's occupationType control — drives which field group (Professional vs Student) the template renders. */
  occupationType = signal<'PROFESSIONAL' | 'STUDENT'>('PROFESSIONAL');
  showPasswordSection = signal(false);
  changingPassword = signal(false);

  profileCompletion = computed(() => this.user()?.profileCompletion ?? 0);

  completionRingClass = computed(() => {
    const pct = this.profileCompletion();
    if (pct >= 100) return 'ring--complete';
    if (pct >= 80) return 'ring--great';
    if (pct >= 60) return 'ring--good';
    if (pct >= 40) return 'ring--fair';
    if (pct >= 20) return 'ring--low';
    return 'ring--start';
  });

  /** Hex twin of completionRingClass()'s bands — feeds the conic-gradient
   * progress ring's --ring-clr custom property (a CSS custom property can't
   * resolve a SCSS variable, so the same stepped scale is duplicated here
   * as literal hex from _colors.scss). */
  completionRingColor = computed(() => {
    const pct = this.profileCompletion();
    if (pct >= 100) return '#16A34A'; // $color-success
    if (pct >= 80)  return '#059669'; // $color-emerald-600
    if (pct >= 60)  return '#0EA5E9'; // $color-info
    if (pct >= 40)  return '#D97706'; // $color-primary-darker
    if (pct >= 20)  return '#D97706'; // $color-warning
    return '#DC2626';                 // $color-danger
  });

  /** Same fields (and the same backend definition) as the percentage above
   * and the Admin → User Details breakdown — see shared/utils/profile-completion. */
  completionItems = computed(() => toProfileCompletionView(this.user()?.profileCompletionBreakdown));

  completedItems = computed(() => this.completionItems().filter(i => i.done));
  pendingItems    = computed(() => this.completionItems().filter(i => !i.done));

  postStatusCounts = computed(() => {
    const posts = this.myPosts();
    return {
      pending:  posts.filter(p => p.status === 'PENDING').length,
      approved: posts.filter(p => p.status === 'APPROVED').length,
      rejected: posts.filter(p => p.status === 'REJECTED').length,
    };
  });

  // Per-tab accent (icon-chip fill + sliding indicator tint) — reuses the
  // exact same colors as the User Dashboard's activity stat tiles
  // (user-dashboard.component.ts's animatedStats) so a given feature reads
  // as the same color everywhere in the app. Personal Info has no
  // dashboard equivalent, so it's left to fall back to the tab bar's
  // default brand amber.
  tabs: ProfileTab[] = [
    { id: 'personal',    label: 'user.profile.tab.personal',   icon: 'bi-person' },
    { id: 'communities', label: 'user.profile.tab.communities',  icon: 'bi-people',         color: '#16A34A', bgColor: '#DCFCE7' },
    { id: 'businesses',  label: 'user.profile.tab.businesses',   icon: 'bi-shop',           color: '#2563EB', bgColor: '#DBEAFE' },
    { id: 'jobs',        label: 'user.profile.tab.jobs',          icon: 'bi-briefcase',     color: '#0D9488', bgColor: '#CCFBF1' },
    { id: 'posts',       label: 'user.profile.tab.posts',         icon: 'bi-file-post',     color: '#F59E0B', bgColor: '#FEF3C7' },
    { id: 'events',      label: 'user.profile.tab.events',        icon: 'bi-calendar-event', color: '#7C3AED', bgColor: '#EDE9FE' },
    { id: 'saved',       label: 'user.profile.tab.saved',         icon: 'bi-bookmark',       color: '#DB2777', bgColor: '#FCE7F3' },
    { id: 'settings',    label: 'user.profile.tab.settings',      icon: 'bi-gear',           color: '#57534E', bgColor: '#E7E5E4' },
  ];

  profCatOptions: SelectOption[] = [
    'Technology', 'Healthcare', 'Education', 'Finance', 'Legal',
    'Marketing', 'Design', 'Engineering', 'Sales', 'Construction',
    'Hospitality', 'Retail', 'Real Estate', 'Other',
  ].map(c => ({ value: c, label: c }));

  occupationTypeOptions: SelectOption[] = [
    { value: 'PROFESSIONAL', label: 'user.profile.occupationOption.professional' },
    { value: 'STUDENT',      label: 'user.profile.occupationOption.student' },
  ];

  ngOnInit(): void {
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

    this.loadProfile();

    // Deep-link support — e.g. the dashboard's "Posts" activity stat links
    // here with ?tab=posts to preselect the matching tab.
    const requestedTab = this.route.snapshot.queryParams['tab'];
    if (requestedTab && this.tabs.some(t => t.id === requestedTab)) {
      this.setTab(requestedTab);
    }

    // Reels: add the tab once the server confirms the feature is on, then
    // honour a ?tab=reels deep link (the create page returns here with it).
    this.reelService.loadConfig().subscribe((config) => {
      if (!config?.enabled || this.tabs.some(t => t.id === 'reels')) return;
      const at = this.tabs.findIndex(t => t.id === 'posts') + 1;
      this.tabs = [
        ...this.tabs.slice(0, at),
        { id: 'reels', label: 'user.profile.tab.reels', icon: 'bi-camera-reels', color: '#E11D48', bgColor: '#FFE4E6' },
        ...this.tabs.slice(at),
      ];
      this.reelsEnabled.set(true);
      if (requestedTab === 'reels') this.setTab('reels');
    });
  }

  loadProfile(): void {
    this.loading.set(true);
    this.userService.getProfile().subscribe({
      next: (user) => { this.user.set(user); this.patchForm(user); this.loading.set(false); },
      error: () => {
        const u = this.authService.currentUser();
        if (u) { this.user.set(u); this.patchForm(u); }
        this.loading.set(false);
      },
    });
  }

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

  setTab(id: string): void {
    this.activeTab.set(id);
    if (id === 'businesses'  && !this.myBusinesses().length)  this.loadMyBusinesses();
    if (id === 'communities' && !this.myCommunities().length) this.loadMyCommunities();
    if (id === 'jobs'        && !this.myJobs().length)        this.loadMyJobs();
    if (id === 'posts'       && !this.myPosts().length)       this.loadMyPosts();
    if (id === 'events'      && !this.myEvents().length)      this.loadMyEvents();
    if (id === 'saved') this.loadSavedByFilter(this.savedFilter());
    if (id === 'settings') this.loadNotificationPreferences();
  }

  // ── Saved Items tab — one type shown at a time via a chip filter, each
  // loaded lazily on first selection (same `!length` guard the other tabs
  // already use for their own "load once" behavior). ──
  setSavedFilter(filter: 'jobs' | 'business' | 'posts' | 'events' | 'reels'): void {
    this.savedFilter.set(filter);
    this.loadSavedByFilter(filter);
  }

  // ('reels' needs nothing here: <app-my-reels mode="saved"> loads itself.)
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
    this.postService.getSavedPosts({ page: 1, limit: 50 }).subscribe({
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

  onSavedJobUnsaved(saved: boolean, id: string): void {
    if (saved) return;
    this.savedJobs.update(l => l.filter(j => j.id !== id));
  }

  onSavedBusinessUnsaved(saved: boolean, id: string): void {
    if (saved) return;
    this.savedBusinesses.update(l => l.filter(b => b.id !== id));
  }

  onSavedPostUnsaved(saved: boolean, id: string): void {
    if (saved) return;
    this.savedPosts.update(l => l.filter(p => p.id !== id));
  }

  onSavedEventUnsaved(saved: boolean, id: string): void {
    if (saved) return;
    this.savedEvents.update(l => l.filter(e => e.id !== id));
  }

  // ── Settings tab — notification preferences (mute-by-type + email
  // digest). Moved here from the Notifications page's gear-icon panel —
  // same NotificationService calls, same signals, just relocated to where
  // account-level settings belong. ──
  preferencesLoading = signal(true);
  mutedTypes = signal<Set<NotificationType>>(new Set());
  emailDigestEnabled = signal(false);
  readonly allNotificationTypes = ALL_NOTIFICATION_TYPES;

  private loadNotificationPreferences(): void {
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

  notificationTypeLabelFor(type: NotificationType): string {
    return notificationTypeLabel(type);
  }

  isNotificationTypeEnabled(type: NotificationType): boolean {
    return !this.mutedTypes().has(type);
  }

  toggleNotificationType(type: NotificationType): void {
    const next = new Set(this.mutedTypes());
    if (next.has(type)) next.delete(type);
    else next.add(type);
    this.mutedTypes.set(next);
    this.notificationService.updatePreferences({ mutedTypes: Array.from(next) }).subscribe({ error: () => {} });
  }

  // ── Settings: blocked members & account deletion ───────────────────────
  blockedMembers = signal<BlockedMember[]>([]);
  deleteConfirmText = signal('');
  deletingAccount = signal(false);

  loadBlockedMembers(): void {
    this.userService.getBlockedMembers().subscribe({ next: (list) => this.blockedMembers.set(list), error: () => {} });
  }

  unblockMember(member: BlockedMember): void {
    this.userService.unblockMember(member.id).subscribe({
      next: () => {
        this.blockedMembers.update((list) => list.filter((m) => m.id !== member.id));
        this.toast.success('shared.block.unblocked');
      },
      error: () => this.toast.error('shared.block.failed'),
    });
  }

  deleteAccount(): void {
    if (this.deleteConfirmText() !== 'DELETE' || this.deletingAccount()) return;
    this.deletingAccount.set(true);
    this.userService.deleteOwnAccount().pipe(finalize(() => this.deletingAccount.set(false))).subscribe({
      next: () => {
        this.toast.success('user.profile.deleteAccount.deleted');
        this.authService.logout();
        this.router.navigate(['/landing']);
      },
      error: () => this.toast.error('user.profile.deleteAccount.failed'),
    });
  }

  chatAllowed = computed(() => this.user()?.chatAllowed !== false);

  toggleChatAllowed(): void {
    const prev = this.chatAllowed();
    const apply = (v: boolean) => {
      const u = this.user();
      if (u) { const updated = { ...u, chatAllowed: v }; this.user.set(updated); this.authService.currentUser.set(updated); }
    };
    apply(!prev);
    this.userService.setChatAllowed(!prev).subscribe({
      error: () => { apply(prev); this.toast.error('user.profile.chatAllowed.failed'); },
    });
  }

  toggleEmailDigest(): void {
    const next = !this.emailDigestEnabled();
    this.emailDigestEnabled.set(next);
    this.notificationService.updatePreferences({ emailDigestEnabled: next }).subscribe({ error: () => {} });
  }

  // ── Row-click navigation — Businesses/Communities/Jobs/Events rows jump
  // to that item's own detail view rather than doing anything inline here. ──

  /** Communities have a real detail route. */
  goToCommunity(id: string): void {
    this.router.navigate(['/user/community', id]);
  }

  /** Businesses now have a real shareable direct route too — same list
   * component, opened via the :id route param instead of the legacy
   * ?businessId= query param. */
  goToBusiness(id: string): void {
    this.router.navigate(['/user/business', id]);
  }

  /** Jobs now have a real shareable direct route too — same list
   * component, opened via the :id route param instead of the legacy
   * ?jobId= query param. */
  goToJob(id: string): void {
    this.router.navigate(['/user/jobs', id]);
  }

  /** Events list everything inline — the list page scrolls to and briefly
   * highlights the matching card via the ?eventId= deep link it already
   * supports (e.g. from the dashboard calendar). */
  goToEvent(id: string): void {
    this.router.navigate(['/user/events'], { queryParams: { eventId: id } });
  }

  /** "Add Job"/"Add Event" — Jobs and Events don't have their own add
   * forms here (they're sizeable, page-specific forms), so these hand off
   * to the respective list page's own Add modal via a ?openAdd=1 deep
   * link it already knows how to consume. */
  goToAddJob(): void {
    this.router.navigate(['/user/jobs'], { queryParams: { openAdd: 1 } });
  }

  goToAddEvent(): void {
    this.router.navigate(['/user/events'], { queryParams: { openAdd: 1 } });
  }

  toggleEdit(): void {
    this.editMode.update(v => !v);
    if (!this.editMode()) { const u = this.user(); if (u) this.patchForm(u); }
  }

  cancelEdit(): void { this.editMode.set(false); const u = this.user(); if (u) this.patchForm(u); }

  onAvatarChange(files: File[]): void { this.avatarFile.set(files[0] ?? null); }

  addInterest(): void {
    const val = this.newInterest().trim();
    if (!val) return;
    this.user.update(u => u ? { ...u, interests: [...u.interests, val] } : u);
    this.newInterest.set('');
  }

  removeInterest(i: number): void {
    this.user.update(u => u ? { ...u, interests: u.interests.filter((_, idx) => idx !== i) } : u);
  }

  onInterestInput(e: Event): void { this.newInterest.set((e.target as HTMLInputElement).value); }
  onInterestKeydown(e: KeyboardEvent): void { if (e.key === 'Enter') { e.preventDefault(); this.addInterest(); } }

  saveProfile(): void {
    if (this.profileForm.invalid) return;
    this.saving.set(true);
    const data: Record<string, any> = { ...this.profileForm.getRawValue(), interests: this.user()?.interests ?? [] };
    if (this.user()?.email || !data['email']) delete data['email'];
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

    this.userService.updateProfile(data, this.avatarFile() ?? undefined).subscribe({
      next: (user) => {
        this.user.set(user); this.authService.currentUser.set(user);
        this.editMode.set(false); this.avatarFile.set(null);
        this.toast.success('user.profile.toast.profileUpdatedSuccessfully'); this.saving.set(false);
      },
      error: () => { this.toast.error('user.profile.toast.failedUpdateProfile'); this.saving.set(false); },
    });
  }

  togglePasswordSection(): void { this.showPasswordSection.update(v => !v); this.passwordForm.reset(); }

  changePassword(): void {
    if (this.passwordForm.invalid) return;
    const { newPassword, confirmPassword } = this.passwordForm.value;
    if (newPassword !== confirmPassword) { this.toast.error('user.profile.toast.passwordsDoNotMatch'); return; }
    this.changingPassword.set(true);
    this.userService.updateProfile({ password: newPassword }).subscribe({
      next: () => { this.toast.success('user.profile.toast.passwordChangedSuccessfully'); this.showPasswordSection.set(false); this.passwordForm.reset(); this.changingPassword.set(false); },
      error: () => { this.toast.error('user.profile.toast.failedChangePassword'); this.changingPassword.set(false); },
    });
  }

  loadMyBusinesses(): void {
    this.loadingBusinesses.set(true);
    this.businessService.getMyBusinesses({ page: 1, limit: 50 }).subscribe({
      next: (r) => { this.myBusinesses.set(r.data); this.loadingBusinesses.set(false); },
      error: () => this.loadingBusinesses.set(false),
    });
  }

  openDeleteBusiness(biz: Business): void {
    this.businessToDelete.set(biz);
    this.showDeleteBusinessModal.set(true);
  }

  closeDeleteBusinessModal(): void {
    this.showDeleteBusinessModal.set(false);
    this.businessToDelete.set(null);
  }

  onBusinessDeleted(id: string): void {
    this.myBusinesses.update(l => l.filter(b => b.id !== id));
  }

  openAddBusiness(): void {
    this.editBusinessId.set(null);
    this.showBusinessModal.set(true);
  }

  openEditBusiness(id: string): void {
    this.editBusinessId.set(id);
    this.showBusinessModal.set(true);
  }

  closeBusinessModal(): void {
    this.showBusinessModal.set(false);
    this.editBusinessId.set(null);
  }

  onBusinessSaved(biz: Business): void {
    const exists = this.myBusinesses().some(b => b.id === biz.id);
    this.myBusinesses.update(list => exists ? list.map(b => b.id === biz.id ? biz : b) : [biz, ...list]);
  }

  loadMyCommunities(): void {
    this.loadingCommunities.set(true);
    this.communityService.getMyCreatedCommunities({ page: 1, limit: 50 }).subscribe({
      next: (r) => { this.myCommunities.set(r.data); this.loadingCommunities.set(false); },
      error: () => this.loadingCommunities.set(false),
    });
  }

  openDeleteCommunity(community: Community): void {
    this.communityToDelete.set(community);
    this.showDeleteCommunityModal.set(true);
  }

  closeDeleteCommunityModal(): void {
    this.showDeleteCommunityModal.set(false);
    this.communityToDelete.set(null);
  }

  onCommunityDeleted(id: string): void {
    this.myCommunities.update(l => l.filter(c => c.id !== id));
  }

  openAddCommunity(): void {
    this.editCommunityId.set(null);
    this.showCommunityModal.set(true);
  }

  openEditCommunity(id: string): void {
    this.editCommunityId.set(id);
    this.showCommunityModal.set(true);
  }

  closeCommunityModal(): void {
    this.showCommunityModal.set(false);
    this.editCommunityId.set(null);
  }

  onCommunitySaved(community: Community): void {
    const exists = this.myCommunities().some(c => c.id === community.id);
    this.myCommunities.update(list => exists ? list.map(c => c.id === community.id ? community : c) : [community, ...list]);
  }

  loadMyJobs(): void {
    this.loadingJobs.set(true);
    this.jobService.getJobs().subscribe({
      next: (r) => { this.myJobs.set(r.data.filter(j => j.userId === this.user()?.id)); this.loadingJobs.set(false); },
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

  loadMyPosts(): void {
    this.loadingPosts.set(true);
    this.postService.getMyPosts({ page: 1, limit: 50 }).subscribe({
      next: (r) => { this.myPosts.set(r.data); this.loadingPosts.set(false); },
      error: () => this.loadingPosts.set(false),
    });
  }

  deletePost(id: string): void {
    if (!confirm(this.translate.instant('user.profile.confirmDeletePost'))) return;
    this.deletingPostId.set(id);
    this.postService.deletePost(id).subscribe({
      next: () => { this.myPosts.update(l => l.filter(p => p.id !== id)); this.toast.success('user.profile.toast.postDeleted'); this.deletingPostId.set(null); },
      error: () => { this.toast.error('user.profile.toast.failedDeletePost'); this.deletingPostId.set(null); },
    });
  }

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
}
