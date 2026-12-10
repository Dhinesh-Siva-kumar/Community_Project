import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/core/router/app_router.dart';
import 'package:tamilya/features/auth/domain/entities/app_user.dart';
import 'package:tamilya/features/auth/presentation/controllers/auth_controller.dart';

void main() {
  const user = AppUser(id: 'u1', userName: 'jo', displayName: 'Jo', role: 'USER');
  const admin = AppUser(id: 'a1', userName: 'boss', displayName: 'Boss', role: 'ADMIN');

  test('the audit log is for Super Admins only', () {
    const superAdmin = AppUser(id: 's1', userName: 'root', displayName: 'Root', role: 'SUPER_ADMIN');
    expect(AppRoutes.redirect(const Authenticated(admin), AppRoutes.adminAuditLog), AppRoutes.adminDashboard);
    expect(AppRoutes.redirect(const Authenticated(superAdmin), AppRoutes.adminAuditLog), isNull);
    expect(AppRoutes.redirect(const Authenticated(admin), AppRoutes.adminUsers), isNull);
  });

  test('unknown session always shows the splash', () {
    expect(AppRoutes.redirect(const AuthUnknown(), AppRoutes.home), AppRoutes.splash);
    expect(AppRoutes.redirect(const AuthUnknown(), AppRoutes.splash), isNull);
  });

  test('signed-out users are kept on guest routes', () {
    const auth = Unauthenticated();
    expect(AppRoutes.redirect(auth, AppRoutes.splash), AppRoutes.greeting);
    expect(AppRoutes.redirect(auth, AppRoutes.home), AppRoutes.greeting);
    expect(AppRoutes.redirect(auth, AppRoutes.adminDashboard), AppRoutes.greeting);
    expect(AppRoutes.redirect(auth, AppRoutes.notifications), AppRoutes.greeting);
    expect(AppRoutes.redirect(auth, AppRoutes.login), isNull);
    expect(AppRoutes.redirect(auth, AppRoutes.register), isNull);
    expect(AppRoutes.redirect(auth, AppRoutes.forgotPassword), isNull);
  });

  group('signed-in user', () {
    const auth = Authenticated(user);

    test('lands on home', () {
      expect(AppRoutes.redirect(auth, AppRoutes.splash), AppRoutes.home);
      expect(AppRoutes.redirect(auth, AppRoutes.login), AppRoutes.home);
      expect(AppRoutes.redirect(auth, AppRoutes.greeting), AppRoutes.home);
    });

    test('can open user pages', () {
      for (final path in [
        AppRoutes.home,
        AppRoutes.community,
        AppRoutes.jobs,
        AppRoutes.events,
        AppRoutes.profile,
        AppRoutes.notifications,
        AppRoutes.messages,
        AppRoutes.messageThread('c1'),
      ]) {
        expect(AppRoutes.redirect(auth, path), isNull, reason: path);
      }
    });

    test('is kept out of the admin console', () {
      expect(AppRoutes.redirect(auth, AppRoutes.adminDashboard), AppRoutes.home);
      expect(AppRoutes.redirect(auth, AppRoutes.adminApproval), AppRoutes.home);
      expect(AppRoutes.redirect(auth, '/admin'), AppRoutes.home);
      // Members never reach the console's copy of the inbox.
      expect(AppRoutes.redirect(auth, AppRoutes.adminMessages), AppRoutes.home);
      expect(AppRoutes.redirect(auth, AppRoutes.adminMessageThread('c1')), AppRoutes.home);
    });
  });

  group('signed-in admin', () {
    const auth = Authenticated(admin);

    test('lands on the admin dashboard', () {
      expect(AppRoutes.redirect(auth, AppRoutes.splash), AppRoutes.adminDashboard);
      expect(AppRoutes.redirect(auth, AppRoutes.login), AppRoutes.adminDashboard);
    });

    test('can open admin pages and notifications', () {
      expect(AppRoutes.redirect(auth, AppRoutes.adminDashboard), isNull);
      expect(AppRoutes.redirect(auth, AppRoutes.adminUsers), isNull);
      expect(AppRoutes.redirect(auth, AppRoutes.notifications), isNull);
      // Admins chat from their own copy of the inbox, so it needs no special
      // case in the redirect — being an /admin/** path is enough.
      expect(AppRoutes.redirect(auth, AppRoutes.adminMessages), isNull);
      expect(AppRoutes.redirect(auth, AppRoutes.adminMessageThread('c1')), isNull);
    });

    test('is kept out of user pages', () {
      expect(AppRoutes.redirect(auth, AppRoutes.home), AppRoutes.adminDashboard);
      expect(AppRoutes.redirect(auth, AppRoutes.jobs), AppRoutes.adminDashboard);
      expect(AppRoutes.redirect(auth, AppRoutes.events), AppRoutes.adminDashboard);
      // Including the member-side inbox: an admin sent there would bounce.
      expect(AppRoutes.redirect(auth, AppRoutes.messages), AppRoutes.adminDashboard);
      expect(AppRoutes.redirect(auth, AppRoutes.messageThread('c1')), AppRoutes.adminDashboard);
    });

    test('a shared reel or profile link lands on its admin equivalent, not a dead-end dashboard', () {
      expect(AppRoutes.redirect(auth, AppRoutes.reelDetail('r1')), AppRoutes.adminReelDetail('r1'));
      expect(AppRoutes.redirect(auth, AppRoutes.memberProfile('u9')), AppRoutes.adminUserDetail('u9'));
      // 'create'/'explore' are member-only reel pages, not ids — still a dashboard bounce.
      expect(AppRoutes.redirect(auth, AppRoutes.reelCreate), AppRoutes.adminDashboard);
      expect(AppRoutes.redirect(auth, AppRoutes.reelsExplore()), AppRoutes.adminDashboard);
    });
  });

  test('isAdminPath only matches the /admin segment', () {
    expect(AppRoutes.isAdminPath('/admin'), isTrue);
    expect(AppRoutes.isAdminPath('/admin/users'), isTrue);
    expect(AppRoutes.isAdminPath('/administrator'), isFalse);
    expect(AppRoutes.isAdminPath('/home'), isFalse);
  });
}
