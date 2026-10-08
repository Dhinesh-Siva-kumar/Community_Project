import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin_dashboard/presentation/screens/admin_dashboard_screen.dart';
import '../../features/auth/domain/entities/app_user.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/greeting/presentation/greeting_screen.dart';
import '../../features/greeting/presentation/splash_screen.dart';
import '../../features/home/presentation/screens/user_home_screen.dart';
import '../../features/shell/presentation/app_shell.dart';
import '../../features/shell/presentation/nav_config.dart';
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
  static const adminProfile = '/admin/profile';

  // Both roles.
  static const notifications = '/notifications';

  /// Reachable only while signed out.
  static const _guestOnly = {greeting, login, register, forgotPassword};

  /// Reachable by any signed-in user.
  static const _sharedSignedIn = {notifications};

  static bool isAdminPath(String location) =>
      location == '/admin' || location.startsWith('/admin/');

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
        if (_sharedSignedIn.contains(location)) return null;
        // Admins stay in the console; users never see it (web admin/noAdmin guards).
        return user.isAdmin == isAdminPath(location) ? null : landing;
    }
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  // Bridge Riverpod → Listenable so go_router re-runs `redirect` whenever the
  // session changes (login, logout, session expiry).
  final authListenable = ValueNotifier<AuthState>(ref.read(authControllerProvider));
  ref
    ..listen<AuthState>(authControllerProvider, (_, next) => authListenable.value = next)
    ..onDispose(authListenable.dispose);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: authListenable,
    debugLogDiagnostics: kDebugMode,
    redirect: (context, state) =>
        AppRoutes.redirect(authListenable.value, state.matchedLocation),
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: AppRoutes.greeting, builder: (_, _) => const GreetingScreen()),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: AppRoutes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      _shell(NavConfig.user, const {AppRoutes.home: UserHomeScreen()}),
      _shell(NavConfig.admin, const {AppRoutes.adminDashboard: AdminDashboardScreen()}),
      // "More" pages and the notifications list: pushed full-screen over the
      // shell. Not built on mobile yet.
      for (final item in [...NavConfig.user.more, ...NavConfig.admin.more])
        _comingSoon(item.path, item.label, item.icon),
      _comingSoon(AppRoutes.notifications, 'Notifications', Icons.notifications_outlined),
    ],
  );
});

/// Bottom-nav shell for [config]; tabs without a screen in [screens] show
/// "Coming soon".
StatefulShellRoute _shell(NavConfig config, Map<String, Widget> screens) {
  return StatefulShellRoute.indexedStack(
    builder: (_, _, shell) => AppShell(shell: shell, config: config),
    branches: [
      for (final tab in config.tabs)
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: tab.path,
              builder: (_, _) =>
                  screens[tab.path] ?? ComingSoonBody(title: tab.label, icon: tab.icon),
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
