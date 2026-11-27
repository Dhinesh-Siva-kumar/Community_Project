import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/core/widgets/dashboard_list_view.dart';
import 'package:tamilya/features/admin_dashboard/domain/entities/admin_entities.dart';
import 'package:tamilya/features/auth/domain/entities/app_user.dart';

import 'helpers/fakes.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<void> pumpApp(
    WidgetTester tester,
    AppUser user, {
    FakeHomeRepository? home,
    FakeAdminDashboardRepository? admin,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: signedInOverrides(user, home: home, admin: admin),
        child: const TamilyaApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inList(Finder f) => find.descendant(of: find.byType(DashboardListView), matching: f);

  Future<void> scrollTo(WidgetTester tester, Finder f) async {
    await tester.dragUntilVisible(f, find.byType(DashboardListView), const Offset(0, -250));
    await tester.pumpAndSettle();
  }

  group('user', () {
    testWidgets('lands on Home with the dashboard sections', (tester) async {
      await pumpApp(tester, testUser);

      expect(find.textContaining('Jo', findRichText: true), findsWidgets);
      expect(find.text('Your Activity'), findsOneWidget);
      expect(find.text('Community Stream'), findsOneWidget);
      expect(find.text('Welcome to Chennai Tamils!'), findsOneWidget);
      expect(find.text('Need help moving house this weekend'), findsOneWidget);
      // Unread notifications badge.
      expect(find.text('3'), findsWidgets);
      // User tabs, no admin tabs.
      for (final label in ['Home', 'Community', 'Reels', 'Business', 'More']) {
        expect(find.widgetWithText(NavigationDestination, label), findsOneWidget);
      }
      expect(find.text('Approval'), findsNothing);

      await scrollTo(tester, find.text('Delivery Driver'));
      expect(find.text('20,000 – 30,000 INR'), findsOneWidget);
      await scrollTo(tester, find.text('Pongal Meetup'));
      await scrollTo(tester, find.text('Anna Stores'));
      expect(find.text('Grocery · Madurai'), findsOneWidget);
    });

    testWidgets('feed tabs filter and like toggles', (tester) async {
      await pumpApp(tester, testUser);

      await tester.tap(inList(find.widgetWithText(ChoiceChip, 'Help')));
      await tester.pumpAndSettle();
      expect(find.text('Need help moving house this weekend'), findsOneWidget);
      expect(find.text('Welcome to Chennai Tamils!'), findsNothing);

      await tester.tap(inList(find.widgetWithText(ChoiceChip, 'All')));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.favorite), findsNothing);
      await scrollTo(tester, find.byIcon(Icons.favorite_border).first);
      await tester.tap(find.byIcon(Icons.favorite_border).first);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.favorite), findsOneWidget);
    });

    testWidgets('scrolling the dashboard does not re-fetch sections', (tester) async {
      final home = FakeHomeRepository();
      await pumpApp(tester, testUser, home: home);

      for (final dy in const <double>[-400, -400, -400, 400, 400, 400, -800]) {
        await tester.drag(find.byType(DashboardListView), Offset(0, dy));
        await tester.pumpAndSettle();
      }
      expect(home.jobFetches, 1);
    });

    testWidgets('joining a suggested community removes it', (tester) async {
      final home = FakeHomeRepository();
      await pumpApp(tester, testUser, home: home);

      await scrollTo(tester, find.text('Tamil Coders'));
      await tester.tap(find.widgetWithText(FilledButton, 'Join'));
      await tester.pumpAndSettle();

      expect(find.text('Joined Tamil Coders'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Join'), findsNothing);
    });

    testWidgets('More lists the extra pages', (tester) async {
      await pumpApp(tester, testUser);

      await tester.tap(find.widgetWithText(NavigationDestination, 'More'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('Events')), findsOneWidget);
      await tester.tap(find.text('Student Connect'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Student Connect'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
    });

    testWidgets('logout from the account menu returns to the greeting', (tester) async {
      await pumpApp(tester, testUser);

      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(OutlinedButton, 'Create account'), findsOneWidget);
    });
  });

  group('admin', () {
    testWidgets('lands on the dashboard with admin tabs and approval badge', (tester) async {
      await pumpApp(tester, testAdmin);

      // The hero badge shows the account's real role.
      expect(find.text('Admin'), findsWidgets);
      expect(find.text('Administrator'), findsNothing);
      expect(find.text('17 active today'), findsOneWidget);
      expect(find.text('6 awaiting review'), findsWidgets);
      expect(find.text('Platform Overview'), findsOneWidget);
      for (final label in ['Dashboard', 'Community', 'Approval', 'Users', 'More']) {
        expect(find.widgetWithText(NavigationDestination, label), findsOneWidget);
      }
      expect(find.descendant(of: find.byType(Badge), matching: find.text('7')), findsWidgets);
      expect(find.text('Community Stream'), findsNothing);
    });

    testWidgets('chart range, activity filter and audit rows', (tester) async {
      final admin = FakeAdminDashboardRepository();
      // Recent Admin Actions is shown to Super Admins only.
      await pumpApp(tester, testSuperAdmin, admin: admin);

      await scrollTo(tester, find.byType(LineChart));
      expect(admin.growthRequests.last.$2.difference(admin.growthRequests.last.$1).inDays,
          ChartRange.d7.daysBack);
      await tester.ensureVisible(find.text('30D'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('30D'));
      await tester.pumpAndSettle();
      expect(admin.growthRequests.last.$2.difference(admin.growthRequests.last.$1).inDays,
          ChartRange.d30.daysBack);

      await scrollTo(tester, find.text('Recent Activity'));
      await scrollTo(tester, find.widgetWithText(ChoiceChip, 'Job 1'));
      expect(find.text('New user registered: Arun'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Job 1'));
      await tester.pumpAndSettle();
      expect(find.text('New user registered: Arun'), findsNothing);
      expect(find.text('New job: "Driver" by Priya'), findsOneWidget);

      await scrollTo(tester, find.text('Recent Admin Actions'));
      await scrollTo(tester, find.textContaining('Post Approved', findRichText: true));
      expect(find.textContaining('System', findRichText: true), findsOneWidget);
    });

    testWidgets('More sheet lists admin pages and logs out', (tester) async {
      await pumpApp(tester, testAdmin);

      await tester.tap(find.widgetWithText(NavigationDestination, 'Users'));
      await tester.pumpAndSettle();
      expect(find.text('Priya S'), findsOneWidget);

      await tester.tap(find.widgetWithText(NavigationDestination, 'More'));
      await tester.pumpAndSettle();
      expect(find.text('Analytics'), findsOneWidget);
      // The full audit log is Super Admin only.
      expect(find.text('Audit Log'), findsNothing);
      await tester.ensureVisible(find.text('Logout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();
      // The More menu asks first.
      expect(find.text('Log out?'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Log out')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(OutlinedButton, 'Create account'), findsOneWidget);
    });
  });

  testWidgets('both dashboards fit a small phone with large text in dark mode', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1.0
      ..platformDispatcher.textScaleFactorTestValue = 1.3
      ..platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.platformDispatcher.clearAllTestValues);

    for (final user in [testUser, testAdmin]) {
      await pumpApp(tester, user);
      // Scroll the whole dashboard; any overflow fails the test.
      for (var i = 0; i < 25; i++) {
        await tester.drag(find.byType(DashboardListView), const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
