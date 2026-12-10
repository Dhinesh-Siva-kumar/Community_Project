import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../features/admin_dashboard/presentation/screens/admin_dashboard_screen.dart';
import '../../features/admin_tools/presentation/admin_communities_screen.dart';
import '../../features/admin_tools/presentation/admin_reports_screen.dart';
import '../../features/admin_tools/presentation/admin_tools_screens.dart';
import '../../features/admin_tools/presentation/admin_user_screens.dart';
import '../../features/admin_tools/presentation/analytics_screen.dart';
import '../../features/approval/presentation/approval_screen.dart';
import '../../features/auth/domain/entities/app_user.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/chat/data/chat_repository.dart' show chatEnabledProvider;
import '../../features/chat/presentation/chat_screens.dart';
import '../../features/community/domain/entities/community.dart';
import '../../features/community/presentation/screens/community_detail_screen.dart';
import '../../features/community/presentation/screens/community_form_screen.dart';
import '../../features/community/presentation/screens/community_list_screen.dart';
import '../../features/community/presentation/screens/create_post_screen.dart';
import '../../features/community/presentation/screens/my_posts_screen.dart';
import '../../features/community_chat/presentation/community_chat_screen.dart';
import '../../features/feed/domain/entities/post.dart';
import '../../features/feed/presentation/screens/post_detail_screen.dart';
import '../../features/follows/presentation/follow_list_screen.dart';
import '../../features/greeting/presentation/greeting_screen.dart';
import '../../features/greeting/presentation/splash_screen.dart';
import '../../features/home/presentation/screens/user_home_screen.dart';
import '../../features/listings/domain/listing.dart';
import '../../features/listings/presentation/category_manager_screen.dart';
import '../../features/listings/presentation/forms/business_form_screen.dart';
import '../../features/listings/presentation/forms/event_form_screen.dart';
import '../../features/listings/presentation/forms/job_form_screen.dart';
import '../../features/listings/presentation/listing_detail_screen.dart';
import '../../features/listings/presentation/listings_screen.dart';
import '../../features/members/presentation/member_profile_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/profile/presentation/account_safety.dart';
import '../../features/profile/presentation/change_password_screen.dart';
import '../../features/profile/presentation/profile_screens.dart';
import '../../features/reels/presentation/admin/admin_reels_screen.dart';
import '../../features/reels/presentation/reel_create_screen.dart';
import '../../features/reels/presentation/reels_screens.dart';
import '../../features/search/search_screen.dart';
import '../../features/shell/presentation/app_shell.dart';
import '../../features/shell/presentation/nav_config.dart';
import '../../features/shell/presentation/widgets/app_nav_bar.dart';
import '../../features/student_connect/data/admin_students_repository.dart';
import '../../features/student_connect/data/catalogue_repository.dart';
import '../../features/student_connect/data/student_connect_repository.dart';
import '../../features/student_connect/presentation/admin_student_detail.dart';
import '../../features/student_connect/presentation/admin_students_screen.dart';
import '../../features/student_connect/presentation/catalogue_screens.dart';
import '../../features/student_connect/presentation/student_connect_screens.dart';
import '../../features/student_connect/presentation/student_forms.dart';
import '../widgets/coming_soon_screen.dart';

abstract final class AppRoutes {
  static const splash = '/splash';
  static const greeting = '/welcome';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';

  // User area (same paths as the web, minus its `/user` prefix).
  static const home = '/home';
  static const community = '/community';
  static const business = '/business';
  static const jobs = '/jobs';
  static const reels = '/reels';
  static const events = '/events';
  static const studentConnect = '/student-connect';
  static const profile = '/profile';

  // Admin console.
  static const adminDashboard = '/admin/dashboard';
  static const adminCommunity = '/admin/community';
  static const adminApproval = '/admin/approval';
  static const adminUsers = '/admin/users';
  static const adminBusiness = '/admin/business';
  static const adminJobs = '/admin/jobs';
  static const adminEvents = '/admin/events';
  static const adminStudents = '/admin/students';
  static const adminAnalytics = '/admin/analytics';
  static const adminAuditLog = '/admin/audit-log';
  static const adminReels = '/admin/reels';
  static const adminReports = '/admin/reports';
  static const adminProfile = '/admin/profile';

  // Both roles.
  static const notifications = '/notifications';
  static const search = '/search';

  static String communityDetail(String id) => '/community/${Uri.encodeComponent(id)}';
  static const newCommunity = '/community/new';
  static String communityChat(String id) => '${communityDetail(id)}/chat';
  static String adminCommunityChat(String id) => '${adminCommunityDetail(id)}/chat';
  static String adminCommunityDetail(String id) => '/admin/community/${Uri.encodeComponent(id)}';
  static const adminNewCommunity = '/admin/community/new';
  static String adminUserDetail(String id) => '/admin/users/${Uri.encodeComponent(id)}';
  static const adminNewUser = '/admin/users/new';
  static const myPosts = '/my-posts';
  static const messages = '/messages';

  /// Admins chat from inside the console. A separate `/admin/**` path (rather
  /// than sharing `/messages`) means the global admin/member redirect below
  /// already lets admins in and keeps members out, with no special cases.
  static const adminMessages = '/admin/messages';
  static String adminStudentDetail(String userId) => '/admin/students/${Uri.encodeComponent(userId)}';
  static String adminModerationChat(String threadId) => '/admin/students/chat/${Uri.encodeComponent(threadId)}';
  static String adminUniversity(int id) => '/admin/students/university/$id';
  static String adminEditCommunity(String id) => '${adminCommunityDetail(id)}/edit';
  static String editCommunity(String id) => '${communityDetail(id)}/edit';
  static String editPost(String communityId, String postId) =>
      '${communityDetail(communityId)}/posts/${Uri.encodeComponent(postId)}/edit';
  static String newPost(String communityId) => '${communityDetail(communityId)}/new-post';
  static String postDetail(String id) => '/posts/${Uri.encodeComponent(id)}';
  static String messageThread(String conversationId) => '/messages/${Uri.encodeComponent(conversationId)}';
  static String adminMessageThread(String conversationId) =>
      '$adminMessages/${Uri.encodeComponent(conversationId)}';
  static String memberProfile(String userId) => '/members/${Uri.encodeComponent(userId)}';
  static String memberFollowers(String userId) => '${memberProfile(userId)}/followers';
  static String memberFollowing(String userId) => '${memberProfile(userId)}/following';
  static String memberFollowRequests(String userId) => '${memberProfile(userId)}/requests';
  static const myReels = '/profile/reels';

  /// Reels, parameterised by a `base` prefix so the admin console can reuse
  /// the same screens under its own path (see [adminReelsWatch] below) — the
  /// same idea as [adminMessages]/[adminMessageThread] above. The zero-arg
  /// members keep working unchanged for every existing member call site.
  static String reelDetailFrom(String base, String id) => '$base/${Uri.encodeComponent(id)}';
  static String reelEditFrom(String base, String id) => '${reelDetailFrom(base, id)}/edit';
  static String reelCreateFrom(String base) => '$base/create';
  static String reelsExploreFrom(String base, {String? hashtag}) =>
      hashtag == null ? '$base/explore' : '$base/explore?tag=${Uri.encodeQueryComponent(hashtag)}';

  static String reelDetail(String id) => reelDetailFrom(reels, id);
  static String reelEdit(String id) => reelEditFrom(reels, id);
  static String get reelCreate => reelCreateFrom(reels);
  static String reelsExplore({String? hashtag}) => reelsExploreFrom(reels, hashtag: hashtag);

  /// The console's own copy of the Reels feed/create/explore/viewer. A
  /// separate `/admin/**` path (rather than sharing `/reels`) means the
  /// global admin/member redirect above already lets admins in and keeps
  /// members out, with no special cases.
  static const adminReelsWatch = '/admin/reels/watch';
  static String get adminReelCreate => reelCreateFrom(adminReelsWatch);
  static String adminReelsExplore({String? hashtag}) => reelsExploreFrom(adminReelsWatch, hashtag: hashtag);
  static String adminReelDetail(String id) => reelDetailFrom(adminReelsWatch, id);
  static String adminReelEdit(String id) => reelEditFrom(adminReelsWatch, id);

  /// `/jobs/:id`, `/business/:id` or `/events/:id`.
  static String newListing(ListingKind kind) => '/${kind.api}/new';
  static String editListing(ListingKind kind, String id) => '/${kind.api}/${Uri.encodeComponent(id)}/edit';
  static String listingDetail(ListingKind kind, String id, {bool admin = false}) =>
      '${admin ? '/admin' : ''}/${kind.api}/${Uri.encodeComponent(id)}';

  /// Approval tab opened on `posts`, `communities` or `other`.
  static String adminApprovalTab(String tab) => '$adminApproval?tab=$tab';

  /// Reachable only while signed out.
  static const _guestOnly = {greeting, login, register, forgotPassword};

  /// Reachable by any signed-in user.
  static const _sharedSignedIn = {notifications};

  static bool isAdminPath(String location) => location == '/admin' || location.startsWith('/admin/');

  /// Where a user lands after sign-in: admins get the console, everyone
  /// else Home (same as the web `navigateAfterAuth`).
  static String landingFor(AppUser user) => user.isAdmin ? adminDashboard : home;

  @visibleForTesting
  static String? redirect(AuthState auth, String location) {
    switch (auth) {
      case AuthUnknown():
        return location == splash ? null : splash;
      case Unauthenticated():
        return _guestOnly.contains(location) ? null : greeting;
      case Authenticated(:final user):
        final landing = landingFor(user);
        if (location == splash || _guestOnly.contains(location)) return landing;
        if (_sharedSignedIn.contains(location) || location.startsWith('/posts/')) return null;
        // A shared reel or profile link an admin followed goes to its admin equivalent
        // instead of a dead-end dashboard bounce (mirrors web's noAdminGuard).
        if (user.isAdmin && !isAdminPath(location)) {
          // 'create'/'explore' aren't reel ids — a shared link is always a real id.
          final reelMatch = RegExp(r'^/reels/([^/?]+)').firstMatch(location);
          final reelId = reelMatch?.group(1);
          if (reelId != null && reelId != 'create' && reelId != 'explore') return adminReelDetail(reelId);
          final memberMatch = RegExp(r'^/members/([^/?]+)').firstMatch(location);
          if (memberMatch != null) return adminUserDetail(memberMatch.group(1)!);
        }
        // The full audit log is Super Admin only (web `roleGuard`).
        if (user.isAdmin && !user.isSuperAdmin && location.split('?').first == adminAuditLog) return landing;
        // Admins stay in the console; users never see it (web admin/noAdmin guards).
        return user.isAdmin == isAdminPath(location) ? null : landing;
    }
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  // Bridge Riverpod → Listenable so go_router re-runs `redirect` whenever the
  // session changes (login, logout, session expiry).
  final authListenable = ValueNotifier<AuthState>(ref.read(authControllerProvider));
  // Only sign-in state and role affect routing; profile edits (name, photo)
  // must not re-run redirects mid-navigation.
  String routingKey(AuthState s) => s is Authenticated ? 'in:${s.user.isAdmin}' : s.runtimeType.toString();
  ref
    ..listen<AuthState>(authControllerProvider, (_, next) {
      if (routingKey(next) != routingKey(authListenable.value)) authListenable.value = next;
    })
    ..onDispose(authListenable.dispose);

  // Chat pages (inbox, threads, community chat) redirect to the landing page while chat is switched off on
  // the server (CHAT_ENABLED); nothing is removed, so a deep link works again once it is turned on.
  String? chatOff(BuildContext _, GoRouterState _) => (ref.read(chatEnabledProvider).value ?? false) ? null : AppRoutes.home;

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: authListenable,
    debugLogDiagnostics: kDebugMode,
    redirect: (context, state) => AppRoutes.redirect(authListenable.value, state.matchedLocation),
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: AppRoutes.greeting, builder: (_, _) => const GreetingScreen()),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: AppRoutes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(path: AppRoutes.forgotPassword, builder: (_, _) => const ForgotPasswordScreen()),
      _shell(NavConfig.user, {
        AppRoutes.home: (_) => const UserHomeScreen(),
        AppRoutes.community: (_) => const CommunityListScreen(),
        AppRoutes.reels: (_) => const ReelsScreen(),
        AppRoutes.business: (_) => const ListingsScreen(kind: ListingKind.business),
      }),
      _shell(NavConfig.admin, {
        AppRoutes.adminDashboard: (_) => const AdminDashboardScreen(),
        // Keyed by tab so `?tab=` from a notification re-selects the queue.
        AppRoutes.adminApproval: (state) {
          final tab = state.uri.queryParameters['tab'];
          return ApprovalScreen(key: ValueKey(tab), initialTab: tab);
        },
        AppRoutes.adminCommunity: (_) => const AdminCommunitiesScreen(),
        AppRoutes.adminUsers: (_) => const AdminUsersScreen(),
      }),
      // Full-screen pages pushed over the shell.
      GoRoute(path: AppRoutes.newCommunity, builder: (_, _) => const CommunityFormScreen()),
      GoRoute(path: AppRoutes.adminNewCommunity, builder: (_, _) => const CommunityFormScreen(admin: true)),
      GoRoute(path: AppRoutes.adminNewUser, builder: (_, _) => const AddUserScreen()),
      GoRoute(
        path: '/admin/users/:id',
        builder: (_, state) => AdminUserDetailScreen(userId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/admin/community/:id',
        builder: (_, state) => CommunityDetailScreen(communityId: state.pathParameters['id']!, admin: true),
        routes: [
          GoRoute(
            path: 'chat',
            redirect: chatOff,
            builder: (_, state) =>
                CommunityChatScreen(communityId: state.pathParameters['id']!, title: state.extra as String?),
          ),
          GoRoute(
            path: 'edit',
            builder: (_, state) => CommunityFormScreen(existing: state.extra as Community?, admin: true),
          ),
        ],
      ),
      GoRoute(
        path: '/community/:id',
        builder: (_, state) => CommunityDetailScreen(communityId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'chat',
            redirect: chatOff,
            builder: (_, state) =>
                CommunityChatScreen(communityId: state.pathParameters['id']!, title: state.extra as String?),
          ),
          GoRoute(
            path: 'edit',
            builder: (_, state) => CommunityFormScreen(existing: state.extra as Community?),
          ),
          GoRoute(
            path: 'posts/:postId/edit',
            builder: (_, state) =>
                CreatePostScreen(communityId: state.pathParameters['id']!, existing: state.extra as Post?),
          ),
          GoRoute(
            path: 'new-post',
            builder: (_, state) => CreatePostScreen(communityId: state.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(
        path: '/posts/:id',
        builder: (_, state) => PostDetailScreen(postId: state.pathParameters['id']!),
      ),
      GoRoute(path: AppRoutes.events, builder: (_, _) => _more(NavConfig.user, const EventsScreen())),
      GoRoute(
        path: AppRoutes.jobs,
        builder: (_, _) => _more(NavConfig.user, const ListingsScreen(kind: ListingKind.jobs)),
      ),
      // Reels: explore/search and the full-screen viewer (`extra` = the list
      // opened from a grid; without it the reel is loaded by id).
      GoRoute(
        path: '/reels/explore',
        builder: (_, state) => ReelsExploreScreen(initialHashtag: state.uri.queryParameters['tag']),
      ),
      GoRoute(path: AppRoutes.reelCreate, builder: (_, _) => const ReelCreateScreen()),
      GoRoute(
        path: '/reels/:id',
        builder: (_, state) =>
            ReelViewerScreen(reelId: state.pathParameters['id']!, args: state.extra as ReelViewerArgs?),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (_, state) => ReelCreateScreen(editReelId: state.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(path: AppRoutes.search, builder: (_, _) => const SearchScreen()),
      // The inbox keeps the bottom navigation (it is a More destination like
      // Events/Jobs); the thread itself is deliberately left bare so an open
      // conversation runs the full height of the screen, with only its own
      // header — the same split the web shell now makes on phones.
      GoRoute(
        path: AppRoutes.messages,
        redirect: chatOff,
        builder: (_, _) => _more(NavConfig.user, const MessagesScreen()),
        routes: [
          GoRoute(
            path: ':conversationId',
            builder: (_, state) =>
                ChatScreen(threadId: state.pathParameters['conversationId']!, title: state.extra as String?),
          ),
        ],
      ),
      // The console's own copy of the same pair. Because this is an `/admin/**`
      // path, the global redirect already admits admins and turns members away.
      GoRoute(
        path: AppRoutes.adminMessages,
        redirect: chatOff,
        builder: (_, _) => _more(NavConfig.admin, const MessagesScreen(basePath: AppRoutes.adminMessages)),
        routes: [
          GoRoute(
            path: ':conversationId',
            builder: (_, state) =>
                ChatScreen(threadId: state.pathParameters['conversationId']!, title: state.extra as String?),
          ),
        ],
      ),
      // The console's own copy of the Reels feed/create/explore/viewer — same
      // screens as the member `/reels*` routes above, told to navigate under
      // this prefix via `basePath` (see ReelsScreen etc. in reels_screens.dart).
      // Wrapped in `_more()` (bottom tab bar) only for the feed itself,
      // matching the member Reels tab; create/explore/viewer/edit are plain
      // full-screen pushes with no bottom nav, matching their member routes.
      GoRoute(
        path: AppRoutes.adminReelsWatch,
        builder: (_, _) => _more(NavConfig.admin, const ReelsScreen(basePath: AppRoutes.adminReelsWatch)),
        routes: [
          GoRoute(
            path: 'explore',
            builder: (_, state) => ReelsExploreScreen(
              initialHashtag: state.uri.queryParameters['tag'],
              basePath: AppRoutes.adminReelsWatch,
            ),
          ),
          GoRoute(
            path: 'create',
            builder: (_, _) => const ReelCreateScreen(basePath: AppRoutes.adminReelsWatch),
          ),
          GoRoute(
            path: ':id',
            builder: (_, state) => ReelViewerScreen(
              reelId: state.pathParameters['id']!,
              args: state.extra as ReelViewerArgs?,
              basePath: AppRoutes.adminReelsWatch,
            ),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, state) => ReelCreateScreen(
                  editReelId: state.pathParameters['id']!,
                  basePath: AppRoutes.adminReelsWatch,
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/members/:userId',
        builder: (_, state) => MemberProfileScreen(userId: state.pathParameters['userId']!),
        routes: [
          GoRoute(
            path: 'followers',
            builder: (_, state) => FollowListScreen(userId: state.pathParameters['userId']!, mode: 'followers'),
          ),
          GoRoute(
            path: 'following',
            builder: (_, state) => FollowListScreen(userId: state.pathParameters['userId']!, mode: 'following'),
          ),
          GoRoute(
            path: 'requests',
            builder: (_, state) => FollowListScreen(userId: state.pathParameters['userId']!, mode: 'requests'),
          ),
        ],
      ),
      GoRoute(path: AppRoutes.myPosts, builder: (_, _) => _more(NavConfig.user, const AllMyPostsScreen())),
      GoRoute(
        path: AppRoutes.studentConnect,
        builder: (_, _) => _more(NavConfig.user, const StudentConnectScreen()),
        routes: [
          GoRoute(
            path: 'profile',
            builder: (_, state) => StudentProfileFormScreen(existing: state.extra as StudentProfile?),
          ),
          GoRoute(
            path: 'mentor',
            builder: (_, state) => MentorFormScreen(profile: state.extra! as StudentProfile),
          ),
          GoRoute(
            path: ':userId',
            builder: (_, state) => StudentProfileScreen(userId: state.pathParameters['userId']!),
          ),
        ],
      ),
      for (final base in [AppRoutes.profile, AppRoutes.adminProfile])
        GoRoute(
          path: base,
          builder: (_, _) =>
              _more(base == AppRoutes.adminProfile ? NavConfig.admin : NavConfig.user, ProfileScreen(basePath: base)),
          routes: [
            GoRoute(path: 'edit', builder: (_, _) => const EditProfileScreen()),
            GoRoute(path: 'saved', builder: (_, _) => const SavedPostsScreen()),
            GoRoute(path: 'reels', builder: (_, _) => const MyReelsScreen()),
            GoRoute(path: 'notifications', builder: (_, _) => const NotificationSettingsScreen()),
            GoRoute(path: 'blocked', builder: (_, _) => const BlockedUsersScreen()),
            GoRoute(path: 'password', builder: (_, _) => const ChangePasswordScreen()),
          ],
        ),
      for (final kind in ListingKind.values) ...[
        GoRoute(path: '/${kind.api}/new', builder: (_, _) => listingForm(kind, null)),
        GoRoute(
          path: '/${kind.api}/:id',
          builder: (_, state) => ListingDetailScreen(kind: kind, id: state.pathParameters['id']!),
          routes: [GoRoute(path: 'edit', builder: (_, state) => listingForm(kind, state.extra as Listing?))],
        ),
        GoRoute(
          path: '/admin/${kind.api}',
          builder: (_, _) => _more(NavConfig.admin, AdminListingsScreen(kind: kind)),
          routes: [
            GoRoute(path: 'new', builder: (_, _) => listingForm(kind, null)),
            GoRoute(
              path: 'categories',
              builder: (_, _) => CategoryManagerScreen(kind: kind),
            ),
            GoRoute(
              path: ':id',
              builder: (_, state) => ListingDetailScreen(kind: kind, id: state.pathParameters['id']!, admin: true),
              routes: [GoRoute(path: 'edit', builder: (_, state) => listingForm(kind, state.extra as Listing?))],
            ),
          ],
        ),
      ],
      GoRoute(path: AppRoutes.adminAuditLog, builder: (_, _) => _more(NavConfig.admin, const AuditLogScreen())),
      GoRoute(path: AppRoutes.adminReels, builder: (_, _) => _more(NavConfig.admin, const AdminReelsScreen())),
      GoRoute(path: AppRoutes.adminReports, builder: (_, _) => _more(NavConfig.admin, const AdminReportsScreen())),
      GoRoute(
        path: AppRoutes.adminStudents,
        builder: (_, _) => _more(NavConfig.admin, const AdminStudentsScreen()),
        routes: [
          GoRoute(
            path: 'chat/:threadId',
            builder: (_, state) {
              final r = state.extra as StudentReport?;
              return ChatModerationScreen(
                threadId: state.pathParameters['threadId']!,
                reporterId: r?.reporterId,
                reporter: r?.reporter,
                target: r?.target,
              );
            },
          ),
          GoRoute(
            path: 'university/:id',
            builder: (_, state) => UniversityCoursesScreen(
              universityId: int.parse(state.pathParameters['id']!),
              university: state.extra as CatalogueUniversity?,
            ),
          ),
          GoRoute(
            path: ':userId',
            builder: (_, state) => AdminStudentDetailScreen(userId: state.pathParameters['userId']!),
          ),
        ],
      ),
      GoRoute(path: AppRoutes.adminAnalytics, builder: (_, _) => _more(NavConfig.admin, const AnalyticsScreen())),
      GoRoute(path: AppRoutes.notifications, builder: (_, _) => const NotificationsScreen()),
      // "More" pages not built on mobile yet.
      for (final item in [...NavConfig.user.more, ...NavConfig.admin.more])
        if (!_built.contains(item.path)) _comingSoon(item.path, item.label, item.icon),
    ],
  );
});

/// The create / edit form for [kind] ([existing] null = create).
Widget listingForm(ListingKind kind, Listing? existing) => switch (kind) {
  ListingKind.jobs => JobFormScreen(existing: existing as Job?),
  ListingKind.business => BusinessFormScreen(existing: existing as Business?),
  ListingKind.events => EventFormScreen(existing: existing as Event?),
};

/// "More" destinations that have real screens (registered above).
const _built = {
  AppRoutes.messages,
  AppRoutes.adminReels,
  AppRoutes.adminReports,
  AppRoutes.events,
  AppRoutes.jobs,
  AppRoutes.myPosts,
  AppRoutes.studentConnect,
  AppRoutes.profile,
  AppRoutes.adminProfile,
  AppRoutes.adminBusiness,
  AppRoutes.adminJobs,
  AppRoutes.adminEvents,
  AppRoutes.adminAuditLog,
  AppRoutes.adminAnalytics,
  AppRoutes.adminStudents,
};

/// Bottom-nav shell for [config]; tabs without a screen in [screens] show
/// "Coming soon".
StatefulShellRoute _shell(NavConfig config, Map<String, Widget Function(GoRouterState)> screens) {
  return StatefulShellRoute.indexedStack(
    builder: (_, _, shell) => AppShell(shell: shell, config: config),
    branches: [
      for (final tab in config.tabs)
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: tab.path,
              builder: (_, state) =>
                  screens[tab.path]?.call(state) ?? ComingSoonBody(title: tr(tab.label), icon: tab.icon),
            ),
          ],
        ),
    ],
  );
}

GoRoute _comingSoon(String path, String title, IconData icon) => GoRoute(
  path: path,
  builder: (_, _) => ComingSoonScreen(title: title, icon: icon),
);

/// A page opened from the More sheet: keeps the bottom navigation with
/// "More" active.
Widget _more(NavConfig config, Widget page) => MorePageFrame(config: config, child: page);
