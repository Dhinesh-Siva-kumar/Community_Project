import { Component, inject, signal, computed, effect, HostListener } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { NgClass } from '@angular/common';
import { RouterOutlet, RouterLink, RouterLinkActive, Router, NavigationEnd } from '@angular/router';
import { filter, map } from 'rxjs/operators';
import { forkJoin } from 'rxjs';
import { AuthService } from '../../core/services/auth.service';
import { ChatService } from '../../core/services/chat.service';
import { FeatureFlagsService } from '../../core/services/feature-flags.service';
import { LayoutService } from '../../core/services/layout.service';
import { PostService } from '../../core/services/post.service';
import { CommunityService } from '../../core/services/community.service';
import { BusinessService } from '../../core/services/business.service';
import { JobService } from '../../core/services/job.service';
import { EventService } from '../../core/services/event.service';
import { StudentConnectService } from '../../core/services/student-connect.service';
import { ReportService } from '../../core/services/report.service';
import { ReelService } from '../../core/services/reel.service';
import { ImageUrlPipe } from '../../shared/pipes/image-url.pipe';
import { NotificationPanelComponent } from '../../shared/components/notification-panel/notification-panel.component';
import { ThemeToggleComponent } from '../../shared/components/theme-toggle/theme-toggle.component';
import { TranslatePipe } from '@ngx-translate/core';
import { LanguageToggleComponent } from '../../shared/components/language-toggle/language-toggle.component';
import { ScrollLockDirective } from '../../shared/directives/scroll-lock.directive';
import { EnumLabelPipe } from '../../shared/pipes/enum-label.pipe';
import { isSuperAdmin } from '../../shared/utils/roles';

interface NavItem {
  label: string;
  icon: string;
  route: string;
  sectionLabel?: string;
  /** Shown to Super Admins only (the backend refuses Admins too). */
  superAdminOnly?: boolean;
}

// Catalog keys, not display text — the template pipes them through
// `| translate`, so the header title follows the language toggle.
const ROUTE_TITLES: Record<string, string> = {
  dashboard:         'nav.dashboard',
  community:         'nav.community',
  business:          'nav.business',
  jobs:              'nav.jobs',
  events:            'nav.events',
  reels:             'nav.reels',
  messages:          'nav.messages',
  'user-management': 'nav.userManagement',
  approval:          'nav.approval',
  reports:           'nav.reports',
  students:          'nav.students',
  analytics:         'nav.analytics',
  'audit-log':       'nav.auditLog',
  profile:           'nav.profile',
};

@Component({
  selector: 'app-admin-layout',
  standalone: true,
  imports: [NgClass, RouterOutlet, RouterLink, RouterLinkActive, ImageUrlPipe, NotificationPanelComponent, ThemeToggleComponent, LanguageToggleComponent, ScrollLockDirective, TranslatePipe, EnumLabelPipe],
  templateUrl: './admin-layout.component.html',
  styleUrls: ['./admin-layout.component.scss'],
})
export class AdminLayoutComponent {
  authService = inject(AuthService);
  chat = inject(ChatService);
  private layoutService     = inject(LayoutService);
  private postService      = inject(PostService);
  private communityService = inject(CommunityService);
  private businessService  = inject(BusinessService);
  private jobService        = inject(JobService);
  private eventService      = inject(EventService);
  private studentConnectService = inject(StudentConnectService);
  private reportService = inject(ReportService);
  private reelService = inject(ReelService);
  private router = inject(Router);

  /** The admin's own manual collapse/expand choice via the toggle button. */
  private manualSidebarCollapsed = signal(false);
  /** Effective collapsed state — also true while a page (e.g. a filter drawer) needs the extra width. */
  sidebarCollapsed = computed(() => this.manualSidebarCollapsed() || this.layoutService.forceSidebarCollapsed());
  mobileSidebarOpen = signal(false);
  userDropdownOpen = signal(false);
  isMobile = this.layoutService.isMobile;
  pageTitle = signal('nav.dashboard');

  // Post Approval no longer has its own nav entry/page — it's a tab on the
  // unified Approval page now, so its pending count folds into this single
  // badge alongside Community/Business/Jobs/Events.
  pendingApprovalsCount = signal(0);
  hasPendingApprovals = computed(() => this.pendingApprovalsCount() > 0);

  // Reels are moderated on their own page (video review needs a player), so
  // they carry their own badge rather than folding into the Approval one.
  // The count lives in ReelService so the moderation page can update it live.
  pendingReelsCount = this.reelService.pendingCount;
  hasPendingReels = computed(() => this.pendingReelsCount() > 0);

  pendingReportsCount = signal(0);
  hasPendingReports = computed(() => this.pendingReportsCount() > 0);

  /** Unread chats, for the Messages nav dot. ChatService keeps it live for any signed-in user. */
  hasUnreadMessages = computed(() => this.chat.unreadCount() > 0);
  /** An open chat thread wants the whole phone screen (see LayoutService.hideMobileNav). */
  hideMobileNav = this.layoutService.hideMobileNav;
  /** The Reels feed (reused from /user/reels) wants full-bleed video, no header. */
  immersive = this.layoutService.immersive;

  // `label`/`sectionLabel` hold catalog keys; the template translates them at
  // render so they react to the language toggle.
  navItems: NavItem[] = [
    { label: 'nav.dashboard',      icon: 'bi-grid',           route: '/admin/dashboard'                                             },
    { label: 'nav.community',      icon: 'bi-people',         route: '/admin/community',       sectionLabel: 'nav.section.manage'   },
    { label: 'nav.business',       icon: 'bi-shop',           route: '/admin/business'                                              },
    { label: 'nav.jobs',           icon: 'bi-briefcase',      route: '/admin/jobs'                                                  },
    { label: 'nav.events',         icon: 'bi-calendar-event', route: '/admin/events'                                                },
    { label: 'nav.students',       icon: 'bi-mortarboard',    route: '/admin/students'                                              },
    { label: 'nav.reels',          icon: 'bi-camera-reels',   route: '/admin/reels'                                                 },
    // Messages is listed only while chat is switched on (CHAT_ENABLED on the server).
    ...(inject(FeatureFlagsService).chatEnabled()
      ? [{ label: 'nav.messages',       icon: 'bi-chat-dots',      route: '/admin/messages'                                              }]
      : []),
    { label: 'nav.userManagement', icon: 'bi-person-gear',    route: '/admin/user-management', sectionLabel: 'nav.section.admin'    },
    { label: 'nav.approval',       icon: 'bi-patch-check',    route: '/admin/approval'                                              },
    { label: 'nav.reports',        icon: 'bi-flag',           route: '/admin/reports'                                               },
    { label: 'nav.analytics',      icon: 'bi-graph-up',       route: '/admin/analytics'                                             },
    { label: 'nav.auditLog',       icon: 'bi-clock-history',  route: '/admin/audit-log', superAdminOnly: true                       },
    { label: 'nav.profile',        icon: 'bi-person-circle',  route: '/admin/profile',         sectionLabel: 'nav.section.account'  },
  ];

  // Mobile bottom tab bar surfaces the 4 highest-traffic admin destinations;
  // the "More" tab reuses the sidebar as its overflow sheet — same pattern
  // as user-layout's bottom tab bar. The sheet lists every nav item
  // (including the ones already pinned to the bottom tab bar) so "More"
  // always shows the complete site map, not just the leftovers.
  private readonly bottomTabRoutes = ['/admin/dashboard', '/admin/community', '/admin/approval', '/admin/user-management'];
  bottomTabItems: NavItem[] = this.navItems.filter((i) => this.bottomTabRoutes.includes(i.route));
  sidebarNavItems = computed<NavItem[]>(() =>
    this.navItems.filter((i) => !i.superAdminOnly || isSuperAdmin(this.authService.currentUser()?.role)));

  constructor() {
    // Mirrors the old checkScreenSize() side effect: entering mobile mode
    // clears any desktop-only collapse choice and closes a stale drawer.
    effect(() => {
      if (this.isMobile()) {
        this.manualSidebarCollapsed.set(false);
        this.mobileSidebarOpen.set(false);
      }
    });
    this.updatePageTitle(this.router.url);
    this.loadPendingApprovalsCount();
    this.loadPendingReportsCount();
    this.loadPendingReelsCount();
    this.router.events
      .pipe(
        filter((e): e is NavigationEnd => e instanceof NavigationEnd),
        takeUntilDestroyed(),
      )
      .subscribe((e) => {
        this.updatePageTitle(e.urlAfterRedirects);
        this.loadPendingApprovalsCount();
        this.loadPendingReportsCount();
        this.loadPendingReelsCount();
      });
  }

  /** Skipped entirely while the server has Reels switched off. */
  private loadPendingReelsCount(): void {
    this.reelService.loadConfig().subscribe((config) => {
      if (!config?.enabled) return;
      this.reelService.refreshPendingCount();
    });
  }

  private loadPendingReportsCount(): void {
    this.reportService.getPendingCount().subscribe({
      next: (res) => this.pendingReportsCount.set(res.count),
      error: () => {},
    });
  }

  private loadPendingApprovalsCount(): void {
    forkJoin({
      posts:     this.postService.getPendingCount(),
      community: this.communityService.getPendingCommunitiesCount(),
      business:  this.businessService.getPendingBusinessesCount(),
      jobs:       this.jobService.getPendingJobsCount(),
      events:     this.eventService.getPendingEventsCount(),
      students:   this.studentConnectService.getVerificationQueueCount().pipe(map((r) => ({ count: r.count + r.mentorCount }))),
    }).subscribe({
      next: (res) => this.pendingApprovalsCount.set(
        res.posts.count + res.community.count + res.business.count + res.jobs.count + res.events.count + res.students.count
      ),
      error: () => {},
    });
  }

  @HostListener('document:click', ['$event'])
  onDocumentClick(event: Event): void {
    const target = event.target as HTMLElement;
    if (!target.closest('.user-dropdown-wrapper')) {
      this.userDropdownOpen.set(false);
    }
  }

  toggleSidebar(): void {
    if (this.isMobile()) {
      this.mobileSidebarOpen.update((v) => !v);
    } else {
      this.manualSidebarCollapsed.update((v) => !v);
    }
  }

  closeMobileSidebar(): void {
    this.mobileSidebarOpen.set(false);
  }

  toggleUserDropdown(): void {
    this.userDropdownOpen.update((v) => !v);
  }

  getUserInitials(): string {
    const user = this.authService.currentUser();
    if (!user) return 'A';
    return (user.displayName?.charAt(0) || user.userName?.charAt(0) || 'A').toUpperCase();
  }

  getUserFullName(): string {
    const user = this.authService.currentUser();
    if (!user) return 'Admin';
    return user.displayName || user.userName || 'Admin';
  }

  logout(): void {
    this.authService.logout();
    this.router.navigate(['/auth/login']);
  }

  private updatePageTitle(url: string): void {
    const path = url.split('?')[0].split('#')[0];
    const segments = path.split('/').filter((s) => s && !/^\d+$/.test(s));
    // `/admin/messages/<conversationId>`: the last segment is an id, but the
    // page is still Messages (same special case as the user shell).
    const segment = segments[1] === 'messages'
      ? segments[1]
      : (segments[segments.length - 1] ?? '');
    this.pageTitle.set(ROUTE_TITLES[segment] ?? 'nav.dashboard');
  }

  onNavClick(): void {
    if (this.isMobile()) this.closeMobileSidebar();
  }

  get sidebarLeft(): string {
    return (!this.isMobile() && this.sidebarCollapsed()) ? '70px' : '260px';
  }
}
