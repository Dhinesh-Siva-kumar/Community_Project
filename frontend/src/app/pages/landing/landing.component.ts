import {
  Component, OnInit, OnDestroy, AfterViewInit,
  Inject, PLATFORM_ID, ElementRef, HostBinding, HostListener, NgZone, ViewChild, signal
} from '@angular/core';
import { RouterLink } from '@angular/router';
import { CommonModule, isPlatformBrowser } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { ThemeService } from '../../core/services/theme.service';
import { LanguageService } from '../../core/services/language.service';
import { LanguageToggleComponent } from '../../shared/components/language-toggle/language-toggle.component';
import { SearchableSelectComponent, SelectOption } from '../../shared/components/searchable-select/searchable-select.component';
import { ImageUrlPipe } from '../../shared/pipes/image-url.pipe';
import { ContactService } from '../../core/services/contact.service';
import { PlatformStatsService } from '../../core/services/platform-stats.service';
import { DiscoveryService } from '../../core/services/discovery.service';
import { StudentConnectService } from '../../core/services/student-connect.service';
import { JobPreview, StudentConnectShowcase } from '../../core/models';

interface HeroChip { t: string; x: string; y: string; grad: string; icon: string; }

interface CtaCrowdPerson {
  id: number; x: number; y: number; scale: number;
  variant: 'primary' | 'fade-dark' | 'fade-mid' | 'fade-light'; delay: string;
}

interface ModulePreviewRow {
  id: string; title: string; subtitle: string;
  meta?: string; desc?: string; image?: string | null;
  loc?: string; tags?: string[]; day?: string; mon?: string;
  wk?: string; time?: string; host?: string; hostAvatar?: string | null;
  salary?: string; posted?: string; exp?: string; flag?: string; catIcon?: string;
}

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

// Per-step number-badge colors for the "How It Works" journey cards — matches
// the Figma reference (Tamilya · Why Tamilya Bento Grid, node 19:349) exactly;
// indexed by step position (0-3), not tied to the i18n step content.
const JOURNEY_STEP_ACCENT: ReadonlyArray<{ bg: string; color: string }> = [
  { bg: '#fbeedf', color: '#e9954a' },
  { bg: '#ede8ee', color: '#8356d1' },
  { bg: '#efeeea', color: '#579872' },
  { bg: '#fbeedf', color: '#d96d32' },
];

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
    private translateService: TranslateService,
    private themeService: ThemeService,
    private contactService: ContactService,
    private discoveryService: DiscoveryService,
    private studentConnectService: StudentConnectService,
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

  /** Number-badge colors for a "How It Works" journey card — see JOURNEY_STEP_ACCENT above. */
  journeyAccent(i: number): { bg: string; color: string } {
    return JOURNEY_STEP_ACCENT[i] ?? JOURNEY_STEP_ACCENT[0];
  }

  // ── Closing CTA "crowd" illustration — a decorative pop-in silhouette
  // crowd replacing the old handshake graphic. Ordered back-to-front so
  // foreground figures naturally overlap background ones; colors are the
  // CTA panel's own maroon (--lp-maroon, #6E1B2A) faded toward blush for
  // depth, not a separate palette. ──
  ctaCrowdAnimating = true;

  // y values are vertically compressed a single, even amount toward a pivot
  // near the front row (vs. the original full back-to-front spread) — short
  // without rows pressing into each other. (An earlier, more aggressive
  // double-compression made the rows overlap too much; this single pass
  // keeps the scale-based depth cue readable.) See the matching viewBox.
  readonly ctaCrowd: CtaCrowdPerson[] = [
    // Back row (smallest)
    { id: 1,  x: 245, y: 234.8, scale: 0.42, variant: 'primary',    delay: '0.10s' },
    { id: 2,  x: 340, y: 232.5, scale: 0.48, variant: 'fade-light', delay: '0.05s' },
    { id: 3,  x: 400, y: 234.8, scale: 0.42, variant: 'fade-light', delay: '0.55s' },
    { id: 4,  x: 480, y: 233.4, scale: 0.44, variant: 'primary',    delay: '1.15s' },
    { id: 5,  x: 540, y: 236.1, scale: 0.42, variant: 'fade-light', delay: '0.15s' },
    { id: 6,  x: 598, y: 243.8, scale: 0.42, variant: 'fade-light', delay: '0.70s' },
    // Upper-mid row
    { id: 7,  x: 190, y: 257.3, scale: 0.65, variant: 'fade-light', delay: '1.25s' },
    { id: 8,  x: 505, y: 248.3, scale: 0.60, variant: 'fade-dark',  delay: '0.50s' },
    { id: 9,  x: 125, y: 257.3, scale: 0.62, variant: 'primary',    delay: '0.45s' },
    { id: 10, x: 722, y: 257.3, scale: 0.62, variant: 'primary',    delay: '0.60s' },
    // Lower-mid row
    { id: 11, x: 438, y: 261.8, scale: 0.64, variant: 'primary',    delay: '1.20s' },
    { id: 12, x: 652, y: 264.9, scale: 0.62, variant: 'fade-dark',  delay: '1.35s' },
    { id: 13, x: 362, y: 270.8, scale: 0.85, variant: 'primary',    delay: '1.30s' },
    { id: 14, x: 295, y: 275.3, scale: 0.92, variant: 'fade-mid',   delay: '0.20s' },
    { id: 15, x: 500, y: 275.3, scale: 0.92, variant: 'fade-mid',   delay: '1.40s' },
    // Front row (largest foreground figures)
    { id: 16, x: 222, y: 286.5, scale: 0.95, variant: 'primary',    delay: '1.75s' },
    { id: 17, x: 582, y: 286.5, scale: 0.95, variant: 'primary',    delay: '0.80s' },
    { id: 18, x: 408, y: 306.8, scale: 1.05, variant: 'fade-dark',  delay: '0.40s' },
  ];

  // ── "How It Works" title/description type themselves in once the journey
  // track scrolls into view. journeyTyped()[i] holds how many characters of
  // that step's title/desc are currently revealed — the template slices the
  // real, LIVE s.title/s.desc (already reactive to language switches via the
  // | translate pipe) by this count, so this state is only ever a number,
  // never a frozen copy of the text itself. See setupJourneyTyping(). ──
  journeyTyped = signal<{ title: number; desc: number }[]>(
    Array.from({ length: 4 }, () => ({ title: 0, desc: 0 }))
  );
  private journeyTypeObserver?: IntersectionObserver;
  private journeyTypeTimers: ReturnType<typeof setTimeout>[] = [];

  /** Watches the journey track and kicks off the per-card typing sequence the first time it scrolls into view. */
  private setupJourneyTyping(): void {
    const track = this.el.nativeElement.querySelector('#how-it-works .hw-track');
    if (!track) return;
    this.journeyTypeObserver = new IntersectionObserver(
      (entries) => {
        entries.forEach(entry => {
          if (entry.isIntersecting) {
            this.startJourneyTyping();
            this.journeyTypeObserver?.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.08, rootMargin: '0px 0px -50px 0px' }
    );
    this.journeyTypeObserver.observe(track);
  }

  /** Schedules the character-by-character reveal for every step, staggered the same $hw-gap (0.6s) apart as the card entrance animations in _design3.scss. */
  private startJourneyTyping(): void {
    const steps = this.translateService.instant('landing.steps') as Array<{ title: string; desc: string }>;
    if (!Array.isArray(steps) || !steps.length) return;

    const reducedMotion = typeof window !== 'undefined'
      && window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;
    if (reducedMotion) {
      this.journeyTyped.set(steps.map(s => ({ title: s.title.length, desc: s.desc.length })));
      return;
    }

    const HW_GAP_MS = 600;       // keep in sync with $hw-gap in _design3.scss
    const START_OFFSET_MS = 910; // matches when --t + the card-text fade-in settles
    const TITLE_MS_PER_CHAR = 45;
    const DESC_MS_PER_CHAR = 18;
    const GAP_TITLE_TO_DESC = 150;

    this.zone.runOutsideAngular(() => {
      steps.forEach((s, i) => {
        const stepStart = i * HW_GAP_MS + START_OFFSET_MS;
        this.scheduleJourneyField(i, 'title', s.title, stepStart, TITLE_MS_PER_CHAR);
        const descStart = stepStart + s.title.length * TITLE_MS_PER_CHAR + GAP_TITLE_TO_DESC;
        this.scheduleJourneyField(i, 'desc', s.desc, descStart, DESC_MS_PER_CHAR);
      });
    });
  }

  private scheduleJourneyField(i: number, field: 'title' | 'desc', text: string, startMs: number, msPerChar: number): void {
    for (let c = 1; c <= text.length; c++) {
      this.journeyTypeTimers.push(setTimeout(() => {
        this.zone.run(() => this.journeyTyped.update(arr => {
          const next = [...arr];
          next[i] = { ...next[i], [field]: c };
          return next;
        }));
      }, startMs + c * msPerChar));
    }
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

  // `city` is the main Tamil hub there.
  countryPreview = [
    { code: 'us', name: 'United States',  city: 'New York',  tz: 'America/New_York',  accent: '#3C3B6E' },
    { code: 'sg', name: 'Singapore',      city: 'Singapore', accent: '#EF3340' },
    { code: 'gb', name: 'United Kingdom', city: 'London',    tz: 'Europe/London',     accent: '#C8102E' },
    { code: 'ca', name: 'Canada',         city: 'Toronto',   tz: 'America/Toronto',   accent: '#FF0000' },
    { code: 'au', name: 'Australia',      city: 'Sydney',    tz: 'Australia/Sydney',  accent: '#00247D' },
    { code: 'de', name: 'Germany',        city: 'Berlin',    tz: 'Europe/Berlin',     accent: '#DD0000' },
    { code: 'it', name: 'Italy',          city: 'Rome',      tz: 'Europe/Rome',       accent: '#008C45' },
    { code: 'fr', name: 'France',         city: 'Paris',     tz: 'Europe/Paris',      accent: '#0055A4' },
    { code: 'nl', name: 'Netherlands',    city: 'Amsterdam', accent: '#21468B' },
    { code: 'se', name: 'Sweden',         city: 'Stockholm', accent: '#006AA7' },
  ];

  // Carousel edge state: whether more cards exist to the left/right.
  ctState = signal({ left: false, right: true });

  onCountryScroll(): void {
    const el = this.countryScrollRef?.nativeElement;
    if (!el) return;
    const max = el.scrollWidth - el.clientWidth;
    const pos = el.scrollLeft;
    this.ctState.set({ left: pos > 4, right: pos < max - 4 });
  }

  scrollCountries(direction: 'left' | 'right'): void {
    const el = this.countryScrollRef?.nativeElement;
    if (!el) return;
    const step = Math.max(el.clientWidth * 0.8, 240);
    el.scrollBy({ left: direction === 'left' ? -step : step, behavior: 'smooth' });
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

  // Position (in %) of module node `i` on the hub circle, starting at 12 o'clock.
  nodeXY(i: number, total: number): [number, number] {
    const a = (-90 + (i * 360) / total) * (Math.PI / 180);
    return [+(50 + 38 * Math.cos(a)).toFixed(2), +(50 + 38 * Math.sin(a)).toFixed(2)];
  }

  nextSlide(total: number): void { this.goto(this.slide() + 1, total); }
  prevSlide(total: number): void { this.goto(this.slide() - 1, total); }

  // Real content for the slider's `.uc.ucm` preview rows (up to 3 per
  // module, matching the reference's row count) — fetched once on init.
  private modulePreviews = signal<ModulePreviews>({ communities: [], events: [], jobs: [], business: [] });

  // ── Module cards masonry ("Everything In One App") ──
  // Column (0 = left, 1 = right) per card index. Cards 1 and 2 are pinned
  // left/right; every later card goes to whichever column is currently
  // shorter, measured from the rendered card heights, so the two columns stay
  // balanced however much data each card ends up showing.
  private modCols = signal<number[]>([]);
  private masonryRo?: ResizeObserver;
  private masonryMo?: MutationObserver;
  private masonryFrame = 0;

  colOf(i: number): number {
    return this.modCols()[i] ?? i % 2;
  }

  private setupMasonry(): void {
    const section = (this.el.nativeElement as HTMLElement).querySelector<HTMLElement>('#categories');
    if (!section) return;
    const schedule = () => {
      cancelAnimationFrame(this.masonryFrame);
      this.masonryFrame = requestAnimationFrame(() => this.zone.run(() => this.layoutMasonry(section)));
    };
    this.masonryRo = new ResizeObserver(schedule);
    const observeCards = () => {
      this.masonryRo!.disconnect();
      section.querySelectorAll('article[data-mod-i]').forEach((el) => this.masonryRo!.observe(el));
      // cards moved between columns are new DOM nodes — make sure they still reveal
      section.querySelectorAll('.rv:not(.in)').forEach((el) => this.revealObserver?.observe(el));
    };
    this.zone.runOutsideAngular(() => {
      this.masonryMo = new MutationObserver(() => { observeCards(); schedule(); });
      this.masonryMo.observe(section, { childList: true, subtree: true });
    });
    observeCards();
    schedule();
  }

  private layoutMasonry(section: HTMLElement): void {
    const cards = Array.from(section.querySelectorAll<HTMLElement>('article[data-mod-i]'))
      .sort((a, b) => Number(a.dataset['modI']) - Number(b.dataset['modI']));
    if (!cards.length) return;
    const gap = 20;
    const heights = [0, 0];
    const cols = cards.map((card, i) => {
      const col = i < 2 ? i : (heights[0] <= heights[1] ? 0 : 1);
      heights[col] += card.offsetHeight + gap;
      return col;
    });
    if (cols.join() !== this.modCols().join()) this.modCols.set(cols);
  }

  // Student Connect card: real totals + newest students (null until loaded / on error).
  studentShowcase = signal<StudentConnectShowcase | null>(null);

  // Events card: index of the event shown in the preview banner (hover/focus
  // on a list row sets it; leaving the list resets to the next upcoming one).
  evActive = signal(0);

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

  // About section: one icon per `aboutChips` value (by index).
  readonly aboutValueIcons = ['bi-heart-fill', 'bi-shield-check', 'bi-people-fill', 'bi-globe2'];

  // "Why Tamilya" photo strip — real moments of life abroad, in order.
  readonly whyMoments = [
    { img: '/assets/landing/why/why-a-settling-in-london.jpg', caption: 'landing.why_caption_a' },
    { img: '/assets/landing/why/why-b-sunday-with-friends-amsterdam.jpg', caption: 'landing.why_caption_b' },
    { img: '/assets/landing/why/why-c-calling-home-paris.jpg', caption: 'landing.why_caption_c' },
    { img: '/assets/landing/why/why-d-campus-days.jpg', caption: 'landing.why_caption_d' },
    { img: '/assets/landing/why/why-e-pongal-abroad.jpg', caption: 'landing.why_caption_e' },
  ];

  private formatEventTime(t?: string | null): string | undefined {
    const match = t ? /^(\d{1,2}):(\d{2})/.exec(t) : null;
    if (!match) return undefined;
    const h = Number(match[1]);
    return `${h % 12 || 12}:${match[2]} ${h < 12 ? 'AM' : 'PM'}`;
  }

  // ── Jobs card formatting ──
  private formatSalary(j: JobPreview): string | undefined {
    if (j.salaryHidden || (j.salaryMin == null && j.salaryMax == null)) return undefined;
    const fmt = (n: number) => {
      try {
        return j.salaryCurrency
          ? new Intl.NumberFormat('en', { style: 'currency', currency: j.salaryCurrency, notation: 'compact', maximumFractionDigits: 1 }).format(n)
          : new Intl.NumberFormat('en', { notation: 'compact', maximumFractionDigits: 1 }).format(n);
      } catch { return String(n); }
    };
    const range = j.salaryMin != null && j.salaryMax != null && j.salaryMin !== j.salaryMax
      ? `${fmt(j.salaryMin)}–${fmt(j.salaryMax)}`
      : fmt((j.salaryMin ?? j.salaryMax)!);
    const per: Record<string, string> = { Monthly: '/mo', Yearly: '/yr', Annual: '/yr', Hourly: '/hr', Weekly: '/wk', Daily: '/day' };
    return range + (j.salaryType ? per[j.salaryType] ?? '' : '');
  }

  private formatAge(days: number): string {
    if (days <= 0) return 'Today';
    if (days < 7) return `${days}d ago`;
    if (days < 30) return `${Math.floor(days / 7)}w ago`;
    return `${Math.floor(days / 30)}mo ago`;
  }

  private formatExperience(min?: number | null, max?: number | null): string | undefined {
    if (min == null && max == null) return undefined;
    if (min != null && max != null && min !== max) return `${min}–${max} yrs exp`;
    const n = (min ?? max)!;
    return n === 0 ? 'Fresher' : `${n}+ yrs exp`;
  }

  private loadModulePreviews(): void {
    this.studentConnectService.getShowcase().subscribe({
      next: (sc) => this.studentShowcase.set(sc),
      error: () => {},
    });
    const where = (...parts: (string | undefined | null)[]) => parts.filter(Boolean).join(' · ');
    this.discoveryService.getCommunitiesPreview({ limit: 4 }).subscribe({
      next: (res) => this.modulePreviews.update((p) => ({ ...p, communities: res.data.map(c => ({
        id: c.id, title: c.name, subtitle: where(c.categoryName, c.country),
        meta: `${c.memberCount.toLocaleString()} members`, desc: c.description ?? undefined, image: c.image,
      })) })),
      error: () => {},
    });
    this.discoveryService.getEventsPreview({ limit: 3 }).subscribe({
      next: (res) => this.modulePreviews.update((p) => ({ ...p, events: res.data.map(e => {
        const dt = new Date(e.eventDate);
        return {
          id: e.id, title: e.title, subtitle: e.eventCategory ?? '',
          loc: where(e.location, e.country), tags: e.eventMode ? [e.eventMode] : [],
          // event_date is a calendar date stored as UTC midnight — read it in UTC so
          // viewers west of UTC don't see the previous day.
          day: String(dt.getUTCDate()), mon: dt.toLocaleDateString('en', { month: 'short', timeZone: 'UTC' }),
          wk: dt.toLocaleDateString('en', { weekday: 'short', timeZone: 'UTC' }), time: this.formatEventTime(e.eventTime),
          host: e.organizer?.displayName ?? undefined, hostAvatar: e.organizer?.avatar ?? null,
          image: e.coverImage,
        };
      }) })),
      error: () => {},
    });
    this.discoveryService.getJobsPreview({ limit: 3 }).subscribe({
      next: (res) => this.modulePreviews.update((p) => ({ ...p, jobs: res.data.map(j => {
        const ageDays = Math.floor((Date.now() - new Date(j.createdAt).getTime()) / 86_400_000);
        return {
          id: j.id, title: j.title, subtitle: j.companyName ?? '',
          loc: where(j.city, j.country),
          tags: [j.workMode, j.jobType].filter((v): v is string => !!v),
          image: j.companyLogo,
          salary: this.formatSalary(j),
          posted: this.formatAge(ageDays),
          exp: this.formatExperience(j.expMin, j.expMax),
          flag: j.isClosingSoon ? 'Closing soon' : ageDays <= 3 ? 'New' : undefined,
        };
      }) })),
      error: () => {},
    });
    this.discoveryService.getBusinessesPreview({ limit: 3 }).subscribe({
      next: (res) => this.modulePreviews.update((p) => ({ ...p, business: res.data.map(b => ({
        id: b.id, title: b.name, subtitle: b.category?.name ?? '', catIcon: b.category?.icon,
        loc: where(b.cityName ?? b.city, b.countryName ?? b.country),
        desc: b.description?.trim() || undefined, image: b.logo,
      })) })),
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
      this.setupJourneyTyping();
      this.setupMasonry();
      // after first paint, so the arrow/fade state reflects the real overflow
      requestAnimationFrame(() => this.onCountryScroll());
    }
  }

  ngOnDestroy(): void {
    this.sectionObserver?.disconnect();
    this.revealObserver?.disconnect();
    this.journeyTypeObserver?.disconnect();
    this.journeyTypeTimers.forEach(t => clearTimeout(t));
    this.masonryRo?.disconnect();
    this.masonryMo?.disconnect();
    if (typeof cancelAnimationFrame !== 'undefined') cancelAnimationFrame(this.masonryFrame);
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
