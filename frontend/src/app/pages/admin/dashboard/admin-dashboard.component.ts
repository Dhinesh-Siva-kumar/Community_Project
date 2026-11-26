import { Component, OnInit, OnDestroy, inject, signal, computed, effect } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { forkJoin, of } from 'rxjs';
import { UserService } from '../../../core/services/user.service';
import { PostService } from '../../../core/services/post.service';
import { AuthService } from '../../../core/services/auth.service';
import { CommunityService } from '../../../core/services/community.service';
import { DashboardStats, Post, AuditLog, ChartData, CommunityAnalyticsCounts } from '../../../core/models';
import { enumLabelKey } from '../../../shared/constants/enum-labels';
import { isSuperAdmin } from '../../../shared/utils/roles';
import { DateInputComponent } from '../../../shared/components/date-input/date-input.component';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { LanguageService } from '../../../core/services/language.service';
import { RelativeTimeService } from '../../../core/services/relative-time.service';
import { TranslationService } from '../../../core/services/translation.service';
import { InlineSpinnerComponent } from '../../../shared/components/inline-spinner/inline-spinner.component';
import { finalize } from 'rxjs/operators';
import { auditActionKey, auditResourceKey, getAuditActionColor, getAuditActionIcon, titleCaseCode } from '../../../core/constants/audit-actions';

type OverviewKey =
  | 'users' | 'communities' | 'events' | 'jobs' | 'business' | 'students'
  | 'communityApproval' | 'businessVerification' | 'jobApproval' | 'postApproval' | 'eventApproval'
  | 'studentVerification';

interface OverviewCard {
  key: OverviewKey;
  label: string;
  icon: string;
  tone: string;               // .ov-card--<tone> colour modifier
  route: string;
  queryParams?: Record<string, string>;
  queue?: boolean;            // an approval queue — shows an "awaiting review / all clear" status
}

@Component({
  selector: 'app-admin-dashboard',
  standalone: true,
  imports: [DateInputComponent, CommonModule, FormsModule, RouterLink, TranslatePipe, InlineSpinnerComponent],
  templateUrl: './admin-dashboard.component.html',
  styleUrls: ['./admin-dashboard.component.scss'],
})
export class AdminDashboardComponent implements OnInit, OnDestroy {
  private relativeTime  = inject(RelativeTimeService);
  private translate = inject(TranslateService);
  language = inject(LanguageService);
  private translationService = inject(TranslationService);
  private userService = inject(UserService);
  private postService = inject(PostService);
  private authService = inject(AuthService);
  private communityService = inject(CommunityService);
  private clockTimer?: number;

  // Same background photo used behind user-dashboard's hero banner —
  // reused here so the admin welcome header matches that treatment
  // (photo + low-opacity wash) instead of a flat gradient.
  readonly heroImage = '/assets/worldimages.png';

  loading         = signal(true);
  stats           = signal<DashboardStats | null>(null);
  pendingPosts    = signal<Post[]>([]);
  auditLogs       = signal<AuditLog[]>([]);
  chartData       = signal<ChartData | null>(null);
  communityCounts = signal<CommunityAnalyticsCounts | null>(null);
  today           = signal(new Date());

  // Final overview numbers, straight from the stats payload.
  overviewTargets = computed<Record<OverviewKey, number>>(() => {
    const s = this.stats();
    return {
      users: s?.totalUsers ?? 0,
      communities: s?.totalCommunities ?? 0,
      events: s?.totalEvents ?? 0,
      jobs: s?.totalJobs ?? 0,
      business: s?.totalBusinesses ?? 0,
      students: s?.totalStudents ?? 0,
      communityApproval: s?.pendingCommunityApproval ?? 0,
      businessVerification: s?.pendingBusinessVerification ?? 0,
      jobApproval: s?.pendingJobApproval ?? 0,
      postApproval: s?.pendingPosts ?? 0,
      eventApproval: s?.pendingEventApproval ?? 0,
      studentVerification: s?.pendingStudentVerification ?? 0,
    };
  });

  // Overview KPI counters animate up from 0 on first load — a small
  // "alive" touch on the numbers that matter most on the page.
  animatedOverview = signal<Record<OverviewKey, number>>({
    users: 0, communities: 0, events: 0, jobs: 0, business: 0, students: 0,
    communityApproval: 0, businessVerification: 0, jobApproval: 0, postApproval: 0, eventApproval: 0,
    studentVerification: 0,
  });
  private overviewAnimFrame: number | null = null;

  // Platform Overview is split into two groups so the grid reads by meaning:
  // plain totals first, then the queues an admin actually has to act on.
  readonly overviewTotals: OverviewCard[] = [
    { key: 'users',       label: 'admin.dashboard.totalUsers',       icon: 'bi-people-fill',          tone: 'blue',   route: '/admin/user-management' },
    { key: 'communities', label: 'admin.dashboard.totalCommunities', icon: 'bi-diagram-3-fill',       tone: 'indigo', route: '/admin/community' },
    { key: 'events',      label: 'admin.dashboard.totalEvents',      icon: 'bi-calendar-event-fill',  tone: 'sky',    route: '/admin/events' },
    { key: 'jobs',        label: 'admin.dashboard.totalJobs',        icon: 'bi-briefcase-fill',       tone: 'green',  route: '/admin/jobs' },
    { key: 'business',    label: 'admin.dashboard.totalBusinesses',  icon: 'bi-building',             tone: 'rose',   route: '/admin/business' },
    { key: 'students',    label: 'admin.dashboard.totalStudents',    icon: 'bi-mortarboard-fill',     tone: 'orange', route: '/admin/students' },
  ];

  readonly overviewQueues: OverviewCard[] = [
    { key: 'communityApproval',    label: 'admin.dashboard.communitiesPending', icon: 'bi-people',          tone: 'amber',   route: '/admin/approval', queryParams: { tab: 'community' }, queue: true },
    { key: 'businessVerification', label: 'admin.dashboard.businessPending',    icon: 'bi-shop',            tone: 'purple',  route: '/admin/approval', queryParams: { tab: 'business' },  queue: true },
    { key: 'jobApproval',          label: 'admin.dashboard.jobsPending',        icon: 'bi-clipboard-check', tone: 'jade',    route: '/admin/approval', queryParams: { tab: 'jobs' },      queue: true },
    { key: 'postApproval',         label: 'admin.dashboard.postsPending',       icon: 'bi-hourglass-split', tone: 'fuchsia', route: '/admin/approval', queryParams: { tab: 'posts' },     queue: true },
    { key: 'eventApproval',        label: 'admin.dashboard.eventsPending',      icon: 'bi-calendar-check',  tone: 'cyan',    route: '/admin/approval', queryParams: { tab: 'events' },    queue: true },
    { key: 'studentVerification',  label: 'admin.dashboard.studentsPending',    icon: 'bi-mortarboard',     tone: 'orange',  route: '/admin/approval', queryParams: { tab: 'students' }, queue: true },
  ];

  newestUsers = computed(() => this.stats()?.newestUsers ?? []);

  displayCount(c: OverviewCard): number { return this.animatedOverview()[c.key]; }
  hasPending(c: OverviewCard): boolean { return !!c.queue && this.overviewTargets()[c.key] > 0; }

  // Sum of every approval queue — shown beside the "Needs attention" heading.
  pendingTotal = computed(() =>
    this.overviewQueues.filter(c => c.queue).reduce((sum, c) => sum + this.overviewTargets()[c.key], 0));

  // Growth Trends date range
  loadingChart  = signal(false);
  chartPreset   = signal<'7d' | '30d' | '90d' | 'custom'>('7d');
  chartFrom     = signal<string>(this.isoDaysAgo(6));
  chartTo       = signal<string>(this.isoDaysAgo(0));
  chartRangeMax = this.isoDaysAgo(0); // date inputs can't select into the future

  // Pagination & Filter for Recent Activity
  activityCurrentPage    = signal(1);
  activityItemsPerPage   = signal(6);
  activitySelectedFilter = signal<string | 'all'>('all');

  // Filtered and paginated activity list
  filteredActivity = computed(() => {
    const activity = this.stats()?.recentActivity ?? [];
    const filter = this.activitySelectedFilter();
    
    if (filter === 'all') {
      return activity;
    }
    return activity.filter(item => item.type === filter);
  });

  paginatedActivity = computed(() => {
    const filtered = this.filteredActivity();
    const page = this.activityCurrentPage();
    const itemsPerPage = this.activityItemsPerPage();
    const startIdx = (page - 1) * itemsPerPage;
    return filtered.slice(startIdx, startIdx + itemsPerPage);
  });

  activityTotalPages = computed(() => {
    const filtered = this.filteredActivity();
    const itemsPerPage = this.activityItemsPerPage();
    return Math.ceil(filtered.length / itemsPerPage);
  });

  // Activity types present in the feed, with counts, for the filter chips
  activityTypeCounts = computed(() => {
    const counts = new Map<string, number>();
    for (const a of this.stats()?.recentActivity ?? []) counts.set(a.type, (counts.get(a.type) ?? 0) + 1);
    return Array.from(counts, ([type, count]) => ({ type, count })).sort((a, b) => b.count - a.count);
  });

  // "Showing 1–6 of 10" for the feed footer
  activityRange = computed(() => {
    const total = this.filteredActivity().length;
    const per = this.activityItemsPerPage();
    const from = total === 0 ? 0 : (this.activityCurrentPage() - 1) * per + 1;
    return { from, to: Math.min(from + per - 1, total), total };
  });

  // ── Dynamic content translation (Tamil) — recent-activity feed ──
  // Backend composes these as plain English sentences mixing static
  // phrasing with embedded names (see users.service.ts's `activity` map) —
  // no i18n keys to hook into, so this goes through the same OpenAI path
  // as free-text content elsewhere. Keyed by the message text itself since
  // activity items carry no stable id.
  isTranslatingActivity = signal(false);
  private translatedActivity = signal<Map<string, string>>(new Map());

  constructor() {
    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const items = this.paginatedActivity();
      if (!isTamil || items.length === 0) {
        this.translatedActivity.set(new Map());
        return;
      }
      const fields: Record<string, string> = {};
      items.forEach((item, index) => { if (item.message) fields[String(index)] = item.message; });
      if (Object.keys(fields).length === 0) return;

      this.isTranslatingActivity.set(true);
      this.translationService.translateFields(fields, 'ta')
        .pipe(finalize(() => this.isTranslatingActivity.set(false)))
        .subscribe((translated) => {
          if (this.language.languageVersion() !== version) return;
          const map = new Map<string, string>();
          items.forEach((item, index) => {
            const value = translated[String(index)];
            if (value) map.set(item.message, value);
          });
          this.translatedActivity.set(map);
        });
    });
  }

  /** Read path templates use instead of `item.message` directly. */
  displayActivityMessage(item: { message: string }): string {
    return this.translatedActivity().get(item.message) ?? item.message;
  }

  // Helper to generate page numbers for pagination
  getPageNumbers(): number[] {
    const totalPages = this.activityTotalPages();
    return Array.from({ length: totalPages }, (_, i) => i + 1);
  }

  // Derived bar height arrays — normalised 0–100 relative to max value in each series
  userBars      = computed(() => this._normalise(this.chartData()?.users));
  communityBars = computed(() => this._normalise(this.chartData()?.communities));
  postBars      = computed(() => this._normalise(this.chartData()?.posts));

  userValues      = computed(() => this.chartData()?.users        ?? []);
  communityValues = computed(() => this.chartData()?.communities  ?? []);
  postValues      = computed(() => this.chartData()?.posts        ?? []);

  // "2026-06-14" → "Jun 14"
  dayLabel(iso: string): string {
    return new Date(iso + 'T00:00:00').toLocaleDateString('en-US', { month: 'short', day: 'numeric' });
  }

  chartLabels = computed(() =>
    (this.chartData()?.labels ?? []).map(d => this.dayLabel(d))
  );

  private _normalise(values?: number[]): number[] {
    if (!values?.length) return [20, 40, 30, 60, 50, 80, 100];
    const max = Math.max(...values, 1);
    return values.map(v => Math.max(8, Math.round((v / max) * 100)));
  }

  // ── Line chart geometry (0–100 viewBox, indexed to each series' own max) ──
  chartPointCount = computed(() => this.chartLabels().length || 7);

  chartX = computed(() => {
    const n = this.chartPointCount();
    const step = n > 1 ? 100 / (n - 1) : 0;
    return Array.from({ length: n }, (_, i) => Number((i * step).toFixed(2)));
  });

  private toPolyline(bars: number[]): string {
    const xs = this.chartX();
    return bars.map((v, i) => `${xs[i] ?? 0},${(100 - v).toFixed(2)}`).join(' ');
  }

  userLine      = computed(() => this.toPolyline(this.userBars()));
  communityLine = computed(() => this.toPolyline(this.communityBars()));
  postLine      = computed(() => this.toPolyline(this.postBars()));

  // Simple first-vs-last % change over the selected Growth Trends range —
  // powers the delta badge on the hero KPI tiles (Users/Communities/Posts).
  metricDeltaPct(values: number[]): number {
    if (!values.length) return 0;
    const first = values[0] ?? 0;
    const last = values[values.length - 1] ?? 0;
    if (first === 0) return last > 0 ? 100 : 0;
    return Math.round(((last - first) / first) * 100);
  }

  // ── Hover crosshair ──────────────────────────────────────────
  hoveredIndex = signal<number | null>(null);

  setHoveredIndex(i: number): void { this.hoveredIndex.set(i); }
  clearHoveredIndex(): void { this.hoveredIndex.set(null); }

  hoveredXPct = computed(() => {
    const i = this.hoveredIndex();
    if (i === null) return 0;
    return this.chartX()[i] ?? 0;
  });

  // keep the tooltip card fully inside the chart card at the edges
  tooltipLeftPct = computed(() => Math.min(88, Math.max(12, this.hoveredXPct())));

  // Thin out x-axis text on long ranges (e.g. 90 points) so labels don't collide —
  // the hit column / tooltip still exists for every single day either way.
  chartLabelStride = computed(() => Math.max(1, Math.ceil(this.chartPointCount() / 8)));

  chartRangeLabel = computed(() => {
    // Recompute these labels when the reader switches language.
    this.language.currentLang();
    switch (this.chartPreset()) {
      case '7d':  return this.translate.instant('admin.dashboard.range7');
      case '30d': return this.translate.instant('admin.dashboard.range30');
      case '90d': return this.translate.instant('admin.dashboard.range90');
      default: {
        const from = this.chartFrom(), to = this.chartTo();
        if (!from || !to) return '';
        const fmt = (s: string) => new Date(s + 'T00:00:00').toLocaleDateString('en-US', { month: 'short', day: 'numeric' });
        return `${fmt(from)} – ${fmt(to)}`;
      }
    }
  });

  private isoDaysAgo(n: number): string {
    const d = new Date();
    d.setDate(d.getDate() - n);
    return d.toISOString().slice(0, 10);
  }

  setChartPreset(preset: '7d' | '30d' | '90d'): void {
    this.chartPreset.set(preset);
    const daysBack = preset === '7d' ? 6 : preset === '30d' ? 29 : 89;
    this.chartFrom.set(this.isoDaysAgo(daysBack));
    this.chartTo.set(this.isoDaysAgo(0));
    this.loadChartData();
  }

  showCustomRange(): void {
    this.chartPreset.set('custom');
  }

  onChartFromInput(value: string): void {
    this.chartFrom.set(value);
  }

  onChartToInput(value: string): void {
    this.chartTo.set(value);
  }

  applyCustomChartRange(): void {
    if (!this.chartFrom() || !this.chartTo() || this.chartFrom() > this.chartTo()) return;
    this.loadChartData();
  }

  loadChartData(): void {
    this.loadingChart.set(true);
    this.chartError.set(false);
    this.userService.getChartData(this.chartFrom(), this.chartTo()).subscribe({
      next: (charts) => { this.chartData.set(charts); this.loadingChart.set(false); },
      // Show "—" rather than a misleading 0 when the counts couldn't be loaded.
      error: () => { this.chartError.set(true); this.loadingChart.set(false); },
    });
  }

  /** True when the chart/at-a-glance counts failed to load. */
  chartError = signal(false);

  isSuperAdmin(): boolean {
    return isSuperAdmin(this.authService.currentUser()?.role);
  }

  // Every entry routes to a real, currently-reachable admin page (no dead
  // links to unwired features) — "Review Pending Posts" in particular is a
  // direct shortcut to /admin/approval (Posts is its default tab), so that
  // moderation task is still one click away now that Post Approval no
  // longer has its own standalone page.
  quickActions: { label: string; icon: string; bg: string; color: string; route: string; queryParams?: Record<string, string> }[] = [
    { label: 'admin.dashboard.label.createCommunity',      icon: 'bi-plus-circle',     bg: 'var(--qa-community-bg, #fff3e0)', color: 'var(--activity-pending-post, #855300)', route: '/admin/community'       },
    { label: 'admin.dashboard.label.reviewPendingPosts',  icon: 'bi-hourglass-split', bg: 'var(--qa-approval-bg, #fdecea)',  color: 'var(--activity-emergency-post, #ba1a1a)', route: '/admin/approval', queryParams: { tab: 'posts' } },
    { label: 'admin.dashboard.label.manageUsers',          icon: 'bi-person-gear',     bg: 'var(--qa-users-bg, #e6faf3)',     color: 'var(--qa-users-text, #006c49)', route: '/admin/user-management' },
    { label: 'admin.dashboard.label.businessListings',     icon: 'bi-building',        bg: 'var(--qa-business-bg, #e8f0ff)',  color: 'var(--activity-post, #005ac2)', route: '/admin/business'        },
  ];

  ngOnInit(): void {
    this.load();
    this.loadChartData();
    this.loadCommunityCounts();
    this.clockTimer = window.setInterval(() => this.today.set(new Date()), 60_000);
  }

  loadCommunityCounts(): void {
    this.communityService.getCommunityAnalytics().subscribe({
      next: (counts) => this.communityCounts.set(counts),
      error: () => {},
    });
  }

  ngOnDestroy(): void {
    if (this.clockTimer) clearInterval(this.clockTimer);
    if (this.overviewAnimFrame !== null) cancelAnimationFrame(this.overviewAnimFrame);
  }

  load(): void {
    this.loading.set(true);
    forkJoin({
      stats:   this.userService.getDashboardStats(),
      pending: this.postService.getPendingPosts(),
      // Recent Admin Actions: staff actors only, no sign-in/out. The audit
      // trail is Super Admin only, so Admins don't get this panel.
      audit:   this.isSuperAdmin()
        ? this.userService.getAuditLogs({ limit: 5, scope: 'admin' })
        : of({ data: [] as AuditLog[], total: 0, page: 1, limit: 5, totalPages: 0 }),
    }).subscribe({
      next: ({ stats, pending, audit }) => {
        this.stats.set(stats);
        this.pendingPosts.set(pending.data ?? []);
        this.auditLogs.set(audit.data ?? []);
        this.loading.set(false);
        this.animateOverviewCounters();
      },
      error: () => this.loading.set(false),
    });
  }

  private animateOverviewCounters(): void {
    const targets = this.overviewTargets();
    const keys = Object.keys(targets) as OverviewKey[];

    // Reduced-motion users get the final numbers straight away
    if (window.matchMedia?.('(prefers-reduced-motion: reduce)').matches) {
      this.animatedOverview.set(targets);
      return;
    }

    const duration = 900;
    const start = performance.now();

    const tick = (now: number) => {
      const progress = Math.min((now - start) / duration, 1);
      const eased = 1 - Math.pow(1 - progress, 3);
      const frame = { ...targets };
      for (const k of keys) frame[k] = Math.round(targets[k] * eased);
      this.animatedOverview.set(frame);
      if (progress < 1) this.overviewAnimFrame = requestAnimationFrame(tick);
    };

    this.overviewAnimFrame = requestAnimationFrame(tick);
  }

  // ── Platform at a glance ──
  avgMembersPerCommunity = computed(() => {
    const c = this.communityCounts();
    return c && c.total > 0 ? Math.round(c.totalMembers / c.total) : 0;
  });
  businessActivePct = computed(() => this.pct(this.chartData()?.businessActive, this.chartData()?.businessTotal));
  jobOpenPct        = computed(() => this.pct(this.chartData()?.jobActive, this.chartData()?.jobTotal));
  monthlyActivePct  = computed(() => this.pct(this.stats()?.activeMonth, this.stats()?.totalUsers));

  private pct(part = 0, total = 0): number {
    return total > 0 ? Math.round((part / total) * 100) : 0;
  }

  activityIcon(type: string): string {
    const map: Record<string, string> = {
      user: 'bi-person-plus-fill', pending_post: 'bi-hourglass-split',
      emergency_post: 'bi-exclamation-triangle-fill', post: 'bi-file-earmark-text-fill',
      business: 'bi-shop', event: 'bi-calendar-event-fill', job: 'bi-briefcase-fill',
    };
    return map[type] ?? 'bi-activity';
  }

  activityColor(type: string): string {
    const map: Record<string, string> = {
      user: 'var(--activity-user, #f59e0b)',
      pending_post: 'var(--activity-pending-post, #855300)',
      emergency_post: 'var(--activity-emergency-post, #ba1a1a)',
      post: 'var(--activity-post, #005ac2)',
      business: 'var(--activity-business, #7c3aed)',
      event: 'var(--activity-event, #d97706)',
      job: 'var(--activity-job, #78716c)',
    };
    return map[type] ?? 'var(--activity-default, #a8a29e)';
  }

  activityLabel(type: string): string {
    const map: Record<string, string> = {
      user: 'Member', pending_post: 'Pending post', emergency_post: 'Emergency',
      post: 'Post', business: 'Business', event: 'Event', job: 'Job',
    };
    return map[type] ?? type;
  }

  // ── Activity timeline day grouping ──────────────────────────
  activityDayLabel(dateStr: string): string {
    const d = new Date(dateStr);
    const now = new Date();
    const startOfDay = (dt: Date) => new Date(dt.getFullYear(), dt.getMonth(), dt.getDate()).getTime();
    const diffDays = Math.round((startOfDay(now) - startOfDay(d)) / 86_400_000);
    if (diffDays === 0) return this.translate.instant('time.today');
    if (diffDays === 1) return this.translate.instant('time.yesterday');
    return d.toLocaleDateString('en-US', {
      month: 'short', day: 'numeric',
      year: d.getFullYear() !== now.getFullYear() ? 'numeric' : undefined,
    });
  }

  isNewActivityDay(index: number): boolean {
    if (index === 0) return true;
    const list = this.paginatedActivity();
    return this.activityDayLabel(list[index].createdAt) !== this.activityDayLabel(list[index - 1].createdAt);
  }

  auditInitials(log: AuditLog): string {
    const name = log.actor?.displayName || log.actor?.userName || '?';
    return name.split(' ').map((p: string) => p[0]).join('').toUpperCase().slice(0, 2);
  }

  // Same helpers the Audit Log page uses, so both read identically
  auditColor(action: string): string { return getAuditActionColor(action); }
  auditIcon(action: string): string { return getAuditActionIcon(action); }

  auditActionLabel(action: string): string {
    const key = auditActionKey(action);
    const text = this.translate.instant(key);
    return text === key ? titleCaseCode(action) : (text as string);
  }

  // "Community · Chennai Tamils" — resource type plus its name when the log recorded one
  auditTarget(log: AuditLog): string {
    if (!log.resource) return '';
    const key = auditResourceKey(log.resource);
    const t = this.translate.instant(key);
    const resource = t === key ? titleCaseCode(log.resource) : (t as string);
    const m = (log.metadata ?? {}) as Record<string, unknown>;
    const name = m['name'] ?? m['title'] ?? m['targetUser'] ?? m['deletedUser'] ?? m['createdUser'];
    return name ? `${resource} · ${name}` : resource;
  }

  initials(name?: string | null): string {
    const parts = (name ?? '').trim().split(/\s+/).filter(Boolean);
    return ((parts[0]?.[0] ?? '?') + (parts[1]?.[0] ?? '')).toUpperCase();
  }

  getTimeAgo(dateStr: string): string {
    return this.relativeTime.format(dateStr);
  }

  formatTs(dateStr: string): string {
    return new Date(dateStr).toLocaleString('en-GB', {
      day: 'numeric', month: 'short', year: 'numeric',
      hour: '2-digit', minute: '2-digit',
    }).replace(',', ' ·');
  }

  getAdminFirstName(): string {
    const user = this.authService.currentUser();
    if (!user) return this.translate.instant('enums.role.admin');
    return (user.displayName || user.userName || 'Admin').split(' ')[0];
  }

  // ── Time-aware greeting methods ──────────────────────────────
  
  getGreetingText(): string {
    const hour = new Date().getHours();
    const firstName = this.getAdminFirstName();
    
    if (hour >= 5 && hour < 12) {
      return this.translate.instant('admin.dashboard.greetingMorning', { name: firstName });
    } else if (hour >= 12 && hour < 17) {
      return this.translate.instant('admin.dashboard.greetingAfternoon', { name: firstName });
    } else {
      return this.translate.instant('admin.dashboard.greetingEvening', { name: firstName });
    }
  }

  getGreetingIcon(): string {
    const hour = new Date().getHours();
    
    if (hour >= 5 && hour < 12) {
      return 'bi-sunrise'; // Morning
    } else if (hour >= 12 && hour < 17) {
      return 'bi-sun'; // Afternoon
    } else {
      return 'bi-moon'; // Evening
    }
  }

  getGreetingEmoji(): string {
    const hour = new Date().getHours();
    
    if (hour >= 5 && hour < 12) {
      return '🌅';
    } else if (hour >= 12 && hour < 17) {
      return '☀️';
    } else {
      return '🌙';
    }
  }

  getGreetingColor(): string {
    const hour = new Date().getHours();
    
    if (hour >= 5 && hour < 12) {
      return '#F59E0B'; // Amber (morning warmth)
    } else if (hour >= 12 && hour < 17) {
      return '#FBBF24'; // Bright amber (afternoon brightness)
    } else {
      return 'var(--color-text-muted, #78716C)'; // Muted stone (evening calm)
    }
  }

  getAdminInitials(): string {
    const user = this.authService.currentUser();
    if (!user) return 'A';
    const name = user.displayName || user.userName || 'Admin';
    return name.split(' ').map((n: string) => n[0]).join('').toUpperCase().slice(0, 2);
  }

  getAdminFullName(): string {
    const user = this.authService.currentUser();
    if (!user) return this.translate.instant('enums.role.admin');
    return user.displayName || user.userName || 'Admin';
  }

  /** "Super Admin" / "Admin", from the signed-in account's real role. */
  getAdminRole(): string {
    const role = this.authService.currentUser()?.role;
    return this.translate.instant(enumLabelKey('role', role || 'ADMIN'));
  }

  // ── Pagination & Filter Methods ──────────────────────────────

  setActivityFilter(type: string | 'all'): void {
    this.activitySelectedFilter.set(type);
    this.activityCurrentPage.set(1); // Reset to first page when filtering
  }

  goToActivityPage(page: number): void {
    const totalPages = this.activityTotalPages();
    if (page >= 1 && page <= totalPages) {
      this.activityCurrentPage.set(page);
    }
  }

  goToActivityPreviousPage(): void {
    const currentPage = this.activityCurrentPage();
    if (currentPage > 1) {
      this.goToActivityPage(currentPage - 1);
    }
  }

  goToActivityNextPage(): void {
    const currentPage = this.activityCurrentPage();
    const totalPages = this.activityTotalPages();
    if (currentPage < totalPages) {
      this.goToActivityPage(currentPage + 1);
    }
  }
}
