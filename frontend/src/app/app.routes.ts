import { inject } from '@angular/core';
import { Router, Routes, UrlMatcher } from '@angular/router';
import { adminGuard } from './core/guards/admin.guard';
import { roleGuard } from './core/guards/role.guard';
import { userGuard } from './core/guards/user.guard';
import { chatEnabledGuard } from './core/guards/chat-enabled.guard';
import { guestGuard } from './core/guards/guest.guard';
import { noAdminGuard } from './core/guards/no-admin.guard';
import { unsavedChangesGuard } from './core/guards/unsaved-changes.guard';

/**
 * Matches both `messages` and `messages/:conversationId` in one route, so
 * switching conversation reuses the page (two separate routes would destroy and
 * rebuild it, reloading the inbox each time). Shared by the member shell
 * (`/user/messages`) and the admin console (`/admin/messages`) — it only ever
 * sees the segments below its parent, so the same matcher serves both.
 */
const messagesMatcher: UrlMatcher = (segments) => {
  if (segments[0]?.path !== 'messages' || segments.length > 2) return null;
  return segments[1]
    ? { consumed: segments, posParams: { conversationId: segments[1] } }
    : { consumed: segments };
};

export const routes: Routes = [
  {
    path: '',
    redirectTo: 'landing',
    pathMatch: 'full',
  },

  // Public routes
  {
    path: '',
    loadComponent: () =>
      import('./layouts/public-layout/public-layout.component').then(
        (m) => m.PublicLayoutComponent
      ),
    children: [
      {
        path: 'landing',
        loadComponent: () =>
          import('./pages/landing/landing.component').then(
            (m) => m.LandingComponent
          ),
      },
      {
        path: 'home',
        loadComponent: () =>
          import('./pages/home/home.component').then(
            (m) => m.HomeComponent
          ),
      },
      {
        path: 'discover/:topic',
        loadComponent: () =>
          import('./pages/discover/discover.component').then(
            (m) => m.DiscoverComponent
          ),
      },
      {
        path: 'auth/login',
        canActivate: [guestGuard],
        loadComponent: () =>
          import('./pages/auth/login/login.component').then(
            (m) => m.LoginComponent
          ),
      },
      {
        path: 'auth/register',
        canActivate: [guestGuard],
        loadComponent: () =>
          import('./pages/auth/register/register.component').then(
            (m) => m.RegisterComponent
          ),
      },
      {
        path: 'auth/admin-login',
        canActivate: [guestGuard],
        loadComponent: () =>
          import('./pages/auth/admin-login/admin-login.component').then(
            (m) => m.AdminLoginComponent
          ),
      },
      {
        path: 'auth/forgot-password',
        canActivate: [guestGuard],
        loadComponent: () =>
          import('./pages/auth/forgot-password/forgot-password.component').then(
            (m) => m.ForgotPasswordComponent
          ),
      },
      // Legal pages — public, linked from the Play / App Store listings.
      ...(['privacy', 'terms', 'account-deletion'] as const).map((page) => ({
        path: page,
        data: { page },
        loadComponent: () =>
          import('./pages/legal/legal-page.component').then((m) => m.LegalPageComponent),
      })),
    ],
  },

  // Admin routes
  {
    path: 'admin',
    loadComponent: () =>
      import('./layouts/admin-layout/admin-layout.component').then(
        (m) => m.AdminLayoutComponent
      ),
    canActivate: [adminGuard],
    children: [
      {
        path: '',
        redirectTo: 'dashboard',
        pathMatch: 'full',
      },
      {
        path: 'dashboard',
        loadComponent: () =>
          import('./pages/admin/dashboard/admin-dashboard.component').then(
            (m) => m.AdminDashboardComponent
          ),
      },
      // Admins chat from inside the console, reusing the member Messages page.
      // `base` tells it which prefix to navigate with (see MessagesComponent).
      // Member discovery still goes through /users/members, which only ever
      // returns role USER — so an admin can reach any member, but never the
      // other way round from a search.
      {
        matcher: messagesMatcher,
        canActivate: [chatEnabledGuard],
        data: { base: '/admin/messages' },
        loadComponent: () =>
          import('./pages/user/messages/messages.component').then(
            (m) => m.MessagesComponent
          ),
      },
      {
        path: 'community',
        loadComponent: () =>
          import('./pages/admin/community/admin-community.component').then(
            (m) => m.AdminCommunityComponent
          ),
      },
      {
        path: 'community/:id',
        loadComponent: () =>
          import('./pages/admin/community/community-detail/community-detail.component').then(
            (m) => m.CommunityDetailComponent
          ),
      },
      {
        path: 'approval',
        loadComponent: () =>
          import('./pages/admin/approval/approval.component').then(
            (m) => m.ApprovalComponent
          ),
      },
      {
        path: 'reels',
        loadComponent: () =>
          import('./pages/admin/reels/admin-reels.component').then(
            (m) => m.AdminReelsComponent
          ),
      },
      // The console's own copy of the member Reels feed/create/explore pages
      // — same components as /user/reels, told to navigate under this prefix
      // via `data.base` (see ReelsFeedComponent etc.). adminGuard (above)
      // already admits only admins; no extra guard needed. Fixed paths
      // first — ':id' would otherwise swallow 'create'/'explore'.
      {
        path: 'reels/watch',
        data: { base: '/admin/reels/watch' },
        loadComponent: () =>
          import('./pages/user/reels/reels-feed/reels-feed.component').then(
            (m) => m.ReelsFeedComponent
          ),
      },
      {
        path: 'reels/watch/create',
        data: { base: '/admin/reels/watch' },
        loadComponent: () =>
          import('./pages/user/reels/reel-create/reel-create.component').then(
            (m) => m.ReelCreateComponent
          ),
      },
      {
        path: 'reels/watch/explore',
        data: { base: '/admin/reels/watch' },
        loadComponent: () =>
          import('./pages/user/reels/reels-explore/reels-explore.component').then(
            (m) => m.ReelsExploreComponent
          ),
      },
      {
        path: 'reels/watch/:id',
        data: { base: '/admin/reels/watch' },
        loadComponent: () =>
          import('./pages/user/reels/reels-feed/reels-feed.component').then(
            (m) => m.ReelsFeedComponent
          ),
      },
      {
        path: 'reports',
        loadComponent: () =>
          import('./pages/admin/reports/reports.component').then(
            (m) => m.AdminReportsComponent
          ),
      },
      {
        path: 'students',
        loadComponent: () =>
          import('./pages/admin/student-connect/student-module/student-module.component').then(
            (m) => m.StudentModuleComponent
          ),
      },
      // Student Verification is a tab on the Approval page now — keep the
      // old URL working for bookmarks / existing links.
      {
        path: 'student-connect/verification-queue',
        redirectTo: () => inject(Router).createUrlTree(['/admin/approval'], { queryParams: { tab: 'students' } }),
      },
      {
        path: 'user-management',
        loadComponent: () =>
          import('./pages/admin/user-management/user-management.component').then(
            (m) => m.UserManagementComponent
          ),
      },
      {
        path: 'business',
        canDeactivate: [unsavedChangesGuard],
        loadComponent: () =>
          import('./pages/admin/business/business.component').then(
            (m) => m.AdminBusinessComponent
          ),
      },
      {
        path: 'events',
        canDeactivate: [unsavedChangesGuard],
        loadComponent: () =>
          import('./pages/admin/events/events.component').then(
            (m) => m.AdminEventsComponent
          ),
      },
      {
        path: 'events/:id',
        loadComponent: () =>
          import('./pages/admin/events/event-detail/event-detail.component').then(
            (m) => m.EventDetailComponent
          ),
      },
      {
        path: 'jobs',
        canDeactivate: [unsavedChangesGuard],
        loadComponent: () =>
          import('./pages/admin/jobs/jobs.component').then(
            (m) => m.AdminJobsComponent
          ),
      },
      {
        path: 'analytics',
        loadComponent: () =>
          import('./pages/admin/analytics/analytics.component').then(
            (m) => m.AdminAnalyticsComponent
          ),
      },
      {
        path: 'audit-log',
        // Full audit trail is Super Admin only (backend: audit.router.ts).
        canActivate: [roleGuard],
        data: { roles: ['SUPER_ADMIN'] },
        loadComponent: () =>
          import('./pages/admin/audit-log/audit-log.component').then(
            (m) => m.AuditLogComponent
          ),
      },
      {
        path: 'profile',
        loadComponent: () =>
          import('./pages/admin/profile/profile.component').then(
            (m) => m.AdminProfileComponent
          ),
      },
      {
        path: 'notifications',
        loadComponent: () =>
          import('./pages/shared/notifications/notifications.component').then(
            (m) => m.NotificationsComponent
          ),
      },
    ],
  },

  // User routes
  //
  // No userGuard at this level: jobs/events/business/community pages (and
  // their /:id detail routes, used by shareable links) stay reachable for
  // a guest — the backend already returns a guest-safe version of the data,
  // and each detail view shows a non-blocking "register or log in" banner
  // (see GuestPreviewBannerComponent) alongside the real content rather
  // than hiding it. Only profile and notifications — inherently
  // account-bound — keep userGuard below.
  {
    path: 'user',
    loadComponent: () =>
      import('./layouts/user-layout/user-layout.component').then(
        (m) => m.UserLayoutComponent
      ),
    canActivate: [noAdminGuard],
    children: [
      {
        path: '',
        redirectTo: '/home',
        pathMatch: 'full',
      },
      // The dashboard page's content (stats, post feed, jobs/communities/
      // business widgets) is now embedded directly inside HomeComponent's
      // registered-user view (see pages/home/home.component.html) — nothing
      // is exclusive to this URL anymore, so it just forwards there.
      {
        path: 'dashboard',
        redirectTo: '/home',
        pathMatch: 'full',
      },
      {
        path: 'search',
        loadComponent: () =>
          import('./pages/user/search/search-results.component').then(
            (m) => m.SearchResultsComponent
          ),
      },
      {
        path: 'community',
        loadComponent: () =>
          import('./pages/user/community/user-community.component').then(
            (m) => m.UserCommunityComponent
          ),
      },
      {
        path: 'community/:id',
        loadComponent: () =>
          import('./pages/user/community/community-detail/community-detail.component').then(
            (m) => m.CommunityDetailComponent
          ),
      },
      {
        path: 'business',
        canDeactivate: [unsavedChangesGuard],
        loadComponent: () =>
          import('./pages/user/business/business.component').then(
            (m) => m.UserBusinessComponent
          ),
      },
      {
        // Shareable direct link — same component as the list page (it
        // already has an in-page "detail view" state); reads the :id from
        // the route instead of only the transient ?businessId= query param,
        // so the URL stays a real, bookmarkable/shareable link instead of
        // being stripped right after landing.
        path: 'business/:id',
        canDeactivate: [unsavedChangesGuard],
        loadComponent: () =>
          import('./pages/user/business/business.component').then(
            (m) => m.UserBusinessComponent
          ),
      },
      {
        path: 'events',
        canDeactivate: [unsavedChangesGuard],
        loadComponent: () =>
          import('./pages/user/events/events.component').then(
            (m) => m.UserEventsComponent
          ),
      },
      {
        path: 'events/:id',
        loadComponent: () =>
          import('./pages/user/events/event-detail/event-detail.component').then(
            (m) => m.EventDetailComponent
          ),
      },
      {
        path: 'jobs',
        canDeactivate: [unsavedChangesGuard],
        loadComponent: () =>
          import('./pages/user/jobs/jobs.component').then(
            (m) => m.UserJobsComponent
          ),
      },
      {
        // Shareable direct link — same component as the list page (it
        // already opens a "Job Details" popup for any job by id); reads
        // the :id from the route instead of only the transient ?jobId=
        // query param, so the URL stays a real, bookmarkable/shareable
        // link instead of being stripped right after landing.
        path: 'jobs/:id',
        canDeactivate: [unsavedChangesGuard],
        loadComponent: () =>
          import('./pages/user/jobs/jobs.component').then(
            (m) => m.UserJobsComponent
          ),
      },
      {
        matcher: messagesMatcher,
        canActivate: [userGuard, chatEnabledGuard],
        loadComponent: () =>
          import('./pages/user/messages/messages.component').then(
            (m) => m.MessagesComponent
          ),
      },
      // The old member card now lives on the full profile page.
      { path: 'members/:id', redirectTo: '/profile/:id' },
      // Reels. Fixed paths first — ':id' would otherwise swallow them.
      {
        path: 'reels',
        loadComponent: () =>
          import('./pages/user/reels/reels-feed/reels-feed.component').then(
            (m) => m.ReelsFeedComponent
          ),
      },
      {
        path: 'reels/create',
        canActivate: [userGuard],
        loadComponent: () =>
          import('./pages/user/reels/reel-create/reel-create.component').then(
            (m) => m.ReelCreateComponent
          ),
      },
      {
        path: 'reels/explore',
        loadComponent: () =>
          import('./pages/user/reels/reels-explore/reels-explore.component').then(
            (m) => m.ReelsExploreComponent
          ),
      },
      // A single reel (share links land here) opens in the feed, pinned first.
      {
        path: 'reels/:id',
        loadComponent: () =>
          import('./pages/user/reels/reels-feed/reels-feed.component').then(
            (m) => m.ReelsFeedComponent
          ),
      },
      {
        path: 'student-connect',
        loadComponent: () =>
          import('./pages/user/student-connect/student-connect.component').then(
            (m) => m.StudentConnectComponent
          ),
      },
      {
        path: 'profile',
        canActivate: [userGuard],
        loadComponent: () =>
          import('./pages/user/profile/profile.component').then(
            (m) => m.UserProfileComponent
          ),
      },
      {
        path: 'notifications',
        canActivate: [userGuard],
        loadComponent: () =>
          import('./pages/shared/notifications/notifications.component').then(
            (m) => m.NotificationsComponent
          ),
      },
    ],
  },

  // Short alias for the messaging hub.
  { path: 'messages', redirectTo: '/user/messages', pathMatch: 'full' }, // the target is guarded by chatEnabledGuard
  { path: 'messages/:conversationId', redirectTo: '/user/messages/:conversationId' },

  // Public profile of any member (and your own): /profile/:userId — same shell as the user pages.
  {
    path: 'profile',
    loadComponent: () =>
      import('./layouts/user-layout/user-layout.component').then(
        (m) => m.UserLayoutComponent
      ),
    canActivate: [noAdminGuard],
    children: [
      {
        path: ':userId',
        canActivate: [userGuard],
        loadComponent: () =>
          import('./pages/user/public-profile/public-profile.component').then(
            (m) => m.PublicProfileComponent
          ),
      },
      {
        path: ':userId/followers',
        canActivate: [userGuard],
        data: { followMode: 'followers' },
        loadComponent: () =>
          import('./pages/user/follow-list/follow-list.component').then(
            (m) => m.FollowListComponent
          ),
      },
      {
        path: ':userId/following',
        canActivate: [userGuard],
        data: { followMode: 'following' },
        loadComponent: () =>
          import('./pages/user/follow-list/follow-list.component').then(
            (m) => m.FollowListComponent
          ),
      },
      {
        path: ':userId/requests',
        canActivate: [userGuard],
        data: { followMode: 'requests' },
        loadComponent: () =>
          import('./pages/user/follow-list/follow-list.component').then(
            (m) => m.FollowListComponent
          ),
      },
    ],
  },

  // Your own account settings: /settings — same shell as /profile/:userId, but
  // never nested under :userId since Settings only ever concerns your own account.
  {
    path: 'settings',
    loadComponent: () =>
      import('./layouts/user-layout/user-layout.component').then(
        (m) => m.UserLayoutComponent
      ),
    canActivate: [noAdminGuard],
    children: [
      {
        path: '',
        canActivate: [userGuard],
        loadComponent: () =>
          import('./pages/user/settings/settings.component').then(
            (m) => m.SettingsComponent
          ),
      },
    ],
  },

  // Wildcard
  {
    path: '**',
    redirectTo: 'landing',
  },
];
