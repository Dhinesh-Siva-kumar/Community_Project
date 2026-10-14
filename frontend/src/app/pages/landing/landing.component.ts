import {
  Component, OnInit, OnDestroy, AfterViewInit,
  Inject, PLATFORM_ID, ElementRef, HostBinding, HostListener, NgZone, ViewChild, signal
} from '@angular/core';
import { RouterLink } from '@angular/router';
import { CommonModule, isPlatformBrowser } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { TranslatePipe } from '@ngx-translate/core';
import { ThemeService } from '../../core/services/theme.service';
import { LanguageService } from '../../core/services/language.service';
import { LanguageToggleComponent } from '../../shared/components/language-toggle/language-toggle.component';
import { SearchableSelectComponent, SelectOption } from '../../shared/components/searchable-select/searchable-select.component';
import { ImageUrlPipe } from '../../shared/pipes/image-url.pipe';
import { ContactService } from '../../core/services/contact.service';
import { PlatformStatsService } from '../../core/services/platform-stats.service';
import { DiscoveryService } from '../../core/services/discovery.service';

interface HeroChip { t: string; x: string; y: string; grad: string; icon: string; }

interface ModulePreviewRow { title: string; subtitle: string; }

interface StatMeta { grad: string; avatarColors: string[]; subKey: string; }
interface ModulePreviews {
  communities: ModulePreviewRow[];
  events: ModulePreviewRow[];
  jobs: ModulePreviewRow[];
  business: ModulePreviewRow[];
}

interface ModulePoster { src: string; cls: string; alt: string; }

/** Pinned "snapshot photo" posters per module slide — exact per-module
 * classes/assets from docs/design-3/design-3.reference.dc.html's
 * `.pcol`/`.pst` markup (`.pL`/`.pR` wide pair, `.pA`/`.pB` Communities
 * pair, single centered `.pA` for Business; Students has none). */
const MODULE_POSTERS: Record<string, ModulePoster[]> = {
  communities: [
    { src: '/assets/landing/slider/poster-event-hyderabad-japan-festival.jpg', cls: 'pA pt', alt: 'Hyderabad Japan Festival 2026 poster' },
    { src: '/assets/landing/slider/poster-event-haunted-tvm-halloween.jpg', cls: 'pB', alt: 'Haunted TVM Halloween poster' },
  ],
  events: [
    { src: '/assets/landing/slider/poster-event-careercontacts26-karlsruhe.jpg', cls: 'pL', alt: 'CareerContacts26 Karlsruhe poster' },
    { src: '/assets/landing/slider/poster-job-fair-jobmesse-berlin.jpg', cls: 'pR', alt: '16th Jobmesse Berlin poster' },
  ],
  jobs: [
    { src: '/assets/landing/slider/poster-job-rrb-ntpc.jpg', cls: 'pL', alt: 'RRB NTPC recruitment poster' },
    { src: '/assets/landing/slider/poster-job-cmrl.jpg', cls: 'pR', alt: 'CMRL recruitment poster' },
  ],
  business: [
    { src: '/assets/landing/slider/poster-business-dna-astrology.jpg', cls: 'pA pt', alt: 'DNA Astrology flyer' },
  ],
  students: [],
};

/** Per-category decorative styling for the stats panel, matching the design
 * reference's fixed `stats` array — only the numbers themselves are real
 * (from PlatformStatsService); these colors/gradients are presentation. */
const STAT_META: StatMeta[] = [
  { grad: 'linear-gradient(135deg,#FCD34D,#D97706)', avatarColors: ['#F59E0B', '#FBBF24', '#F97316', '#D97706', '#FCD34D'], subKey: 'landing.stats_sub_countries' },
  { grad: 'linear-gradient(135deg,#34D399,#059669)', avatarColors: ['#10B981', '#F59E0B', '#3B82F6', '#E11D48', '#8B5CF6'], subKey: 'landing.stats_sub_members' },
  { grad: 'linear-gradient(135deg,#60A5FA,#2563EB)', avatarColors: ['#3B82F6', '#60A5FA', '#2563EB', '#93C5FD', '#1D4ED8'], subKey: 'landing.stats_sub_jobs' },
  { grad: 'linear-gradient(135deg,#FDBA74,#EA580C)', avatarColors: ['#F97316', '#FB923C', '#EA580C', '#FDBA74'], subKey: 'landing.stats_sub_businesses' },
  { grad: 'linear-gradient(135deg,#A78BFA,#6D28D9)', avatarColors: ['#8B5CF6', '#A78BFA', '#7C3AED', '#C4B5FD', '#6D28D9'], subKey: 'landing.stats_sub_events' },
];

/** Mirrors UserDashboardComponent.getPostTypeBadge() — same i18n keys and
 * colors as the real post-type badge, so the hero's mini preview matches
 * the actual app instead of inventing its own palette. */
const POST_TYPE_BADGE: Record<string, { labelKey: string; bg: string; color: string }> = {
  EMERGENCY: { labelKey: 'user.dashboard.postType.emergency', bg: '#fef2f2', color: '#b91c1c' },
  HELP:      { labelKey: 'user.dashboard.postType.help',      bg: '#fffbeb', color: '#a16207' },
  ENQUIRY:   { labelKey: 'user.dashboard.postType.enquiry',   bg: '#f5f3ff', color: '#6d28d9' },
  GENERAL:   { labelKey: 'user.dashboard.postType.general',   bg: '#eff6ff', color: '#1d4ed8' },
};

// All visible landing-page text lives in the shared catalogs under the
// `landing.*` namespace — see public/assets/i18n/{en,ta}.json. The card decks
// (features, steps, testimonials, …) are arrays of objects there, so switching
// language swaps titles, descriptions, tags and labels in one shot. Their
// `icon`/`color` fields are presentation, not text: `npm run check:i18n`
// enforces that those stay identical across catalogs.

@Component({
  selector: 'app-landing',
  standalone: true,
  imports: [CommonModule, RouterLink, FormsModule, SearchableSelectComponent, TranslatePipe, LanguageToggleComponent, ImageUrlPipe],
  templateUrl: './landing.component.html',
  styleUrls: ['./landing.component.scss']
})
export class LandingComponent implements OnInit, OnDestroy, AfterViewInit {

  constructor(
    @Inject(PLATFORM_ID) private platformId: object,
    private el: ElementRef,
    private zone: NgZone,
    private languageService: LanguageService,
    private themeService: ThemeService,
    private contactService: ContactService,
    private discoveryService: DiscoveryService,
    public platformStats: PlatformStatsService,
  ) {}

  // ── The hero's "stage" cards show curated sample content rather than
  // live data — the real dev database is too sparse/repetitive to make a
  // good first impression, so this is a deliberately polished look at what
  // the product looks like in use. Content lives in i18n (landing.
  // hero_stage_demo_*), read directly via the translate pipe in the
  // template — same convention as mainCategories/testimonials/etc. below. ──

  /** First-letter avatar fallback for a stage-card row. */
  initialFor(name: string | undefined | null): string {
    const trimmed = (name ?? '').trim();
    return trimmed ? trimmed.charAt(0).toUpperCase() : '?';
  }

  /** Post-type badge (label key + colors) for the Home stage card — see POST_TYPE_BADGE above. */
  postBadge(type: string | undefined): { labelKey: string; bg: string; color: string } {
    return POST_TYPE_BADGE[type ?? 'GENERAL'] ?? POST_TYPE_BADGE['GENERAL'];
  }

  // ── Theme — delegates to the shared ThemeService (see theme.service.ts);
  // this page still binds its own host attribute since landing.component.scss's
  // --lp-* palette is :host[data-theme]-scoped. ──────────────────────────
  get currentTheme(): 'dark' | 'light' { return this.themeService.theme(); }

  @HostBinding('attr.data-theme')
  get theme(): string { return this.currentTheme; }

  /** Exposes lang="en"|"ta" on the host so :host[lang="ta"] SCSS rules apply. */
  @HostBinding('attr.lang')
  get langAttr(): string { return this.languageService.currentLang(); }

  toggleTheme(): void {
    this.themeService.toggleTheme();
  }

  // ── Navbar ──
  navScrolled = false;
  mobileOpen = false;
  activeSection = 'home';

  // "Back to top" — appears once the page has been scrolled down far enough
  // that jumping back up manually would be tedious.
  showScrollTop = false;

  @HostListener('window:scroll')
  onScroll(): void {
    if (isPlatformBrowser(this.platformId)) {
      this.navScrolled = window.scrollY > 40;
      this.showScrollTop = window.scrollY > 600;
    }
  }

  scrollToTop(): void {
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  toggleMobile(): void { this.mobileOpen = !this.mobileOpen; }
  closeMobile(): void { this.mobileOpen = false; }
  setActive(s: string): void { this.activeSection = s; }

  applicationName = 'Tamilya';

  // ── Country Preview (proper nouns — not translated). Links out to the
  // fuller Country Communities list on /discover — this is just a teaser
  // carousel. `accent` is each country's signature flag color, used for a
  // flag-colored hover glow. ──
  @ViewChild('countryScroll') countryScrollRef!: ElementRef<HTMLElement>;

  countryPreview = [
    { code: 'us', name: 'United States',  accent: '#3C3B6E' },
    { code: 'sg', name: 'Singapore',      accent: '#EF3340' },
    { code: 'gb', name: 'United Kingdom', accent: '#C8102E' },
    { code: 'ca', name: 'Canada',         accent: '#FF0000' },
    { code: 'au', name: 'Australia',      accent: '#00247D' },
    { code: 'de', name: 'Germany',        accent: '#DD0000' },
    { code: 'it', name: 'Italy',          accent: '#008C45' },
    { code: 'fr', name: 'France',         accent: '#0055A4' },
    { code: 'nl', name: 'Netherlands',    accent: '#21468B' },
    { code: 'se', name: 'Sweden',         accent: '#006AA7' },
  ];

  scrollCountries(direction: 'left' | 'right'): void {
    const el = this.countryScrollRef?.nativeElement;
    if (!el) return;
    const scrollAmount = 420;
    el.scrollBy({ left: direction === 'left' ? -scrollAmount : scrollAmount, behavior: 'smooth' });
  }

  // ── Contact Form ──
  contact = { firstName: '', lastName: '', email: '', subject: '', message: '' };
  contactSubmitted = false;
  contactSubmitting = signal(false);

  submitContact(): void {
    this.contactSubmitting.set(true);
    this.contactService.submit(this.contact).subscribe({
      next: () => {
        this.contactSubmitted = true;
        this.contactSubmitting.set(false);
      },
      // The global error interceptor already shows a toast on failure.
      error: () => { this.contactSubmitting.set(false); },
    });
  }

  resetContactForm(): void {
    this.contact = { firstName: '', lastName: '', email: '', subject: '', message: '' };
    this.contactSubmitted = false;
  }

  // ── Stats panel ──
  readonly statMeta = STAT_META;

  /** Decorative avatar colors for a stat tile; the Members tile (index 1)
   * overlays real members on top of the same palette — their actual profile
   * photo when they've uploaded one, their real initial otherwise — instead
   * of leaving the circles blank. */
  statAvatars(index: number, recentMembers: { initial: string; avatar: string | null }[]): { bg: string; txt: string; avatar: string | null }[] {
    const colors = this.statMeta[index].avatarColors;
    return colors.map((bg, i) => {
      const member = index === 1 ? recentMembers[i] : undefined;
      return { bg, txt: member?.initial ?? '', avatar: member?.avatar ?? null };
    });
  }

  // ── Hero decorative chips (positions/colors are presentational, see i18n `heroChips`) ──

  // ── Module slider ("Everything In One App") ──
  slide = signal(0);

  goto(i: number, total: number): void {
    if (total <= 0) return;
    this.slide.set((i + total) % total);
  }

  nextSlide(total: number): void { this.goto(this.slide() + 1, total); }
  prevSlide(total: number): void { this.goto(this.slide() - 1, total); }

  // Real content for the slider's `.uc.ucm` preview rows (up to 3 per
  // module, matching the reference's row count) — fetched once on init.
  private modulePreviews = signal<ModulePreviews>({ communities: [], events: [], jobs: [], business: [] });

  previewsFor(key: string): ModulePreviewRow[] {
    return key === 'students' ? [] : this.modulePreviews()[key as keyof ModulePreviews];
  }

  postersFor(key: string): ModulePoster[] {
    return MODULE_POSTERS[key] ?? [];
  }

  private readonly modvisPositions: Record<string, string> = {
    communities: 'center 25%', events: 'center 20%', jobs: 'center 15%', business: 'center 20%', students: 'center 25%',
  };
  modvisPosition(key: string): string {
    return this.modvisPositions[key] ?? 'center 20%';
  }

  // "How It Works" node photos, one per step, in order.
  readonly howPhotos = [
    '/assets/landing/how/how-1-sign-up.jpg',
    '/assets/landing/how/how-2-choose-country.jpg',
    '/assets/landing/how/how-3-get-help.jpg',
    '/assets/landing/how/how-4-connect.jpg',
  ];

  private loadModulePreviews(): void {
    this.discoveryService.getCommunitiesPreview({ limit: 3 }).subscribe({
      next: (res) => this.modulePreviews.update((p) => ({ ...p, communities: res.data.map(c => ({ title: c.name, subtitle: `${c.memberCount} members` })) })),
      error: () => {},
    });
    this.discoveryService.getEventsPreview({ limit: 3 }).subscribe({
      next: (res) => this.modulePreviews.update((p) => ({ ...p, events: res.data.map(e => ({ title: e.title, subtitle: e.country ?? '' })) })),
      error: () => {},
    });
    this.discoveryService.getJobsPreview({ limit: 3 }).subscribe({
      next: (res) => this.modulePreviews.update((p) => ({ ...p, jobs: res.data.map(j => ({ title: j.title, subtitle: j.companyName ?? '' })) })),
      error: () => {},
    });
    this.discoveryService.getBusinessesPreview({ limit: 3 }).subscribe({
      next: (res) => this.modulePreviews.update((p) => ({ ...p, business: res.data.map(b => ({ title: b.name, subtitle: b.category?.name ?? '' })) })),
      error: () => {},
    });
  }

  // ── Observers & lifecycle ──
  private sectionObserver!: IntersectionObserver;
  private revealObserver!: IntersectionObserver;
  private readonly sectionIds = ['home', 'categories', 'why', 'countries', 'how-it-works', 'about', 'trust', 'explore-more', 'contact'];

  ngOnInit(): void {
    this.themeService.applyDefaultIfUnset('light');
    this.platformStats.load();
    this.loadModulePreviews();
  }

  ngAfterViewInit(): void {
    if (isPlatformBrowser(this.platformId)) {
      this.setupSectionObserver();
      this.setupRevealObserver();
    }
  }

  ngOnDestroy(): void {
    this.sectionObserver?.disconnect();
    this.revealObserver?.disconnect();
  }

  private setupSectionObserver(): void {
    this.sectionObserver = new IntersectionObserver(
      (entries) => {
        const visible = entries.filter(e => e.isIntersecting)
          .sort((a, b) => b.intersectionRatio - a.intersectionRatio);
        if (visible.length) {
          this.zone.run(() => {
            this.activeSection = visible[0].target.id;
          });
        }
      },
      { threshold: [0.2, 0.5], rootMargin: '-60px 0px -30% 0px' }
    );
    this.sectionIds.forEach(id => {
      const el = document.getElementById(id);
      if (el) this.sectionObserver.observe(el);
    });
  }

  private setupRevealObserver(): void {
    this.revealObserver = new IntersectionObserver(
      (entries) => {
        entries.forEach(entry => {
          if (entry.isIntersecting) {
            entry.target.classList.add('in');
            this.revealObserver.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.08, rootMargin: '0px 0px -50px 0px' }
    );
    const els = this.el.nativeElement.querySelectorAll('.rv, .rvl, .rvr, .rvs');
    els.forEach((e: Element) => this.revealObserver.observe(e));
  }

}
