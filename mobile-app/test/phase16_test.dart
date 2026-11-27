import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/admin_tools/data/admin_tools_repository.dart';
import 'package:tamilya/features/admin_tools/presentation/admin_tools_controllers.dart';
import 'package:tamilya/features/auth/domain/entities/app_user.dart';

import 'helpers/api_harness.dart';
import 'helpers/fakes.dart';

void main() {
  setUpAll(() => registerFallbackValue(RequestOptions()));

  group('repository', () {
    late ApiHarness api;
    late AdminToolsRepositoryImpl repo;

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
      repo = AdminToolsRepositoryImpl(api.dio);
    });

    test('user detail, activity, create, reset password, delete', () async {
      api
        ..on('GET /users/u2', [
          (200, {
            'id': 'u2',
            'userName': 'priya',
            'displayName': 'Priya',
            'role': 'USER',
            'occupation': 'Nurse',
            'isActive': false,
            'lastActiveAt': '2026-10-01T10:00:00.000Z',
            'activity': {'posts': 3, 'comments': 5, 'communities': 2},
          }),
        ])
        ..on('GET /users/audit-logs', [(200, {'data': <Object>[], 'total': 0, 'page': 1, 'totalPages': 1})])
        ..on('POST /users', [(201, {'id': 'n1', 'userName': 'newbie', 'displayName': 'New', 'role': 'USER'})])
        ..on('POST /users/u2/reset-password', [(200, {'success': true})])
        ..on('DELETE /users/u2', [(200, {'success': true})]);

      final d = await repo.userDetail('u2');
      expect((d.user.name, d.occupation, d.isActive, d.posts, d.comments, d.communities), ('Priya', 'Nurse', false, 3, 5, 2));
      expect(d.lastActiveAt, isNotNull);

      await repo.userActivity('u2');
      expect(api.requests.last.queryParameters, {'userId': 'u2', 'limit': 10});

      final u = await repo.createUser(const NewUserInput(userName: ' newbie ', displayName: 'New', password: 'secret123', email: ' ', countryId: 3));
      expect(ApiHarness.bodyOf(api.requests.last), {'userName': 'newbie', 'displayName': 'New', 'password': 'secret123', 'countryId': 3});
      expect(u.id, 'n1');

      await repo.resetPassword('u2', 'newpass12');
      expect(ApiHarness.bodyOf(api.requests.last), {'newPassword': 'newpass12'});
      await repo.deleteUser('u2');
      expect(api.requests.last.method, 'DELETE');
    });

    test('users list sends sheet filters', () async {
      api.on('GET /users', [(200, {'data': <Object>[], 'total': 0, 'page': 1, 'totalPages': 1})]);
      await repo.users(status: 'blocked', filters: {'role': 'ADMIN', 'sortBy': 'name'});
      expect(api.requests.last.queryParameters, {'page': 1, 'limit': 20, 'status': 'blocked', 'role': 'ADMIN', 'sortBy': 'name'});
    });

    test('analytics overview and audit facets parse', () async {
      api
        ..on('GET /analytics/overview', [
          (200, {
            'userGrowth': {'labels': ['2026-10-01', '2026-10-02'], 'data': [1, 4]},
            'activeUsers': {'today': 2, 'thisWeek': 9, 'thisMonth': 20},
            'countryDistribution': [{'country': 'India', 'count': '7'}],
            'jobActivity': {'posted': {'labels': <Object>[], 'data': <Object>[]}, 'active': 3, 'inactive': 1},
            'businessGrowth': {'registered': {'labels': <Object>[], 'data': <Object>[]}, 'verified': 1, 'active': 2, 'total': 4},
            'communityEngagement': {
              'posts': {'labels': ['a'], 'data': [5]},
              'comments': {'labels': ['a'], 'data': [6]},
              'reactions': {'labels': ['a'], 'data': [7]},
            },
            'retentionRate': {'rate': 33.3, 'eligible': 9, 'returned': 3},
          }),
        ])
        ..on('GET /audit-logs/facets', [
          (200, {
            'actions': ['USER_BLOCKED'],
            'resources': ['users'],
            'actors': [{'id': 'a1', 'displayName': 'Meena', 'userName': 'meena', 'avatar': null}],
          }),
        ]);

      final a = await repo.analytics(from: '2026-10-01', to: '2026-10-07', granularity: 'weekly');
      expect(api.requests.last.queryParameters, {'from': '2026-10-01', 'to': '2026-10-07', 'granularity': 'weekly'});
      expect(AnalyticsOverview.sum(a.userGrowth), 5);
      expect((a.activeToday, a.activeWeek, a.activeMonth), (2, 9, 20));
      expect(a.countries.single, (country: 'India', count: 7));
      expect((a.jobsActive, a.jobsInactive, a.businessTotal), (3, 1, 4));
      expect((a.reactions.data.single, a.retentionRate, a.retentionReturned), (7, 33.3, 3));

      final f = await repo.auditFacets();
      expect(f.actions, ['USER_BLOCKED']);
      expect(f.resources, ['users']);
      expect(f.actors.single.name, 'Meena');
    });
  });

  test('analytics presets map to date ranges and granularity', () {
    final now = DateTime(2026, 10, 11);
    AnalyticsRange r(String preset) => (preset: preset, from: null, to: null, granularity: 'daily');
    expect(AnalyticsRangeController.dates(r('7d'), now: now), ('2026-10-05', '2026-10-11'));
    expect(AnalyticsRangeController.dates(r('30d'), now: now), ('2026-09-12', '2026-10-11'));
    expect(AnalyticsRangeController.dates(r('12m'), now: now), ('2025-10-12', '2026-10-11'));
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(analyticsRangeProvider.notifier).setPreset('12m');
    expect(c.read(analyticsRangeProvider).granularity, 'monthly');
    c.read(analyticsRangeProvider.notifier).setCustom(DateTime(2026, 1, 1), DateTime(2026, 3, 1));
    expect(c.read(analyticsRangeProvider).granularity, 'weekly');
  });

  group('screens', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    Future<FakeAdminToolsRepository> pumpAdmin(WidgetTester tester, {AppUser user = testAdmin}) async {
      tester.view
        ..physicalSize = const Size(800, 2000)
        ..devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final tools = FakeAdminToolsRepository();
      await tester.pumpWidget(ProviderScope(
        retry: (_, _) => null,
        overrides: signedInOverrides(user, adminTools: tools),
        child: const TamilyaApp(),
      ));
      await tester.pumpAndSettle();
      return tools;
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Finder inSheet(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);
    Finder inDialog(Finder f) => find.descendant(of: find.byType(AlertDialog), matching: f);

    testWidgets('users: filters, detail page, reset password, delete', (tester) async {
      final tools = await pumpAdmin(tester);
      await tap(tester, find.widgetWithText(NavigationDestination, 'Users'));

      await tap(tester, find.text('Filters'));
      await tap(tester, inSheet(find.widgetWithText(ChoiceChip, 'Admins')));
      await tap(tester, inSheet(find.widgetWithText(ChoiceChip, 'Name')));
      expect(tools.lastUserFilters, {'role': 'ADMIN', 'sortBy': 'name'});
      await tap(tester, inSheet(find.text('Clear filters')));
      expect(tools.lastUserFilters, isEmpty);
      await tap(tester, inSheet(find.text('Show results')));

      await tap(tester, find.text('Priya S'));
      expect(find.text('User details'), findsOneWidget);
      expect(find.text('Engineer'), findsOneWidget);
      expect(find.text('Comments'), findsOneWidget);
      expect(find.text('User Blocked'), findsOneWidget); // admin action history

      await tap(tester, find.byTooltip('Actions'));
      await tap(tester, find.text('Reset password'));
      final fields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField));
      await tester.enterText(fields.at(0), 'short');
      await tap(tester, inDialog(find.text('Reset')));
      // Same policy as registration.
      expect(find.text('Password must be at least 8 characters'), findsOneWidget);
      await tester.enterText(fields.at(0), 'longenough1');
      await tap(tester, inDialog(find.text('Reset')));
      expect(find.text('Password must contain at least one uppercase letter'), findsOneWidget);
      await tester.enterText(fields.at(0), 'Longenough1!');
      await tester.enterText(fields.at(1), 'Longenough1!');
      await tap(tester, inDialog(find.text('Reset')));
      expect(tools.calls.last, 'reset:u2:Longenough1!');

      await tap(tester, find.byTooltip('Actions'));
      await tap(tester, find.text('Delete user'));
      await tap(tester, inDialog(find.text('Delete')));
      expect(tools.calls, contains('delete:u2'));
      expect(find.text('User details'), findsNothing);
    });

    testWidgets('add user validates and creates', (tester) async {
      final tools = await pumpAdmin(tester);
      await tap(tester, find.widgetWithText(NavigationDestination, 'Users'));
      await tap(tester, find.text('Add user'));

      await tap(tester, find.text('Create user'));
      expect(find.text('3–20 characters'), findsOneWidget);
      expect(find.text('Display name is required'), findsOneWidget);
      expect(find.text('Enter an email or a phone number'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'new_member');
      await tester.enterText(fields.at(1), 'New Member');
      await tester.enterText(fields.at(2), 'new@x.com');
      await tester.enterText(fields.at(4), 'Password1!');
      await tap(tester, find.text('Create user'));
      expect(tools.calls, contains('create:new_member:new@x.com'));
      expect(find.text('Add user'), findsOneWidget); // back on the list (button)
    });

    testWidgets('analytics shows KPIs and switches period; audit log filters', (tester) async {
      // The audit log is Super Admin only.
      final tools = await pumpAdmin(tester, user: testSuperAdmin);
      await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
      await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text('Analytics')));
      expect(find.text('Active today'), findsOneWidget);
      expect(find.text('42.5%'), findsOneWidget);
      expect(find.text('India'), findsOneWidget);
      expect(tools.lastAnalytics?.granularity, 'daily');

      await tap(tester, find.widgetWithText(ChoiceChip, '12 months'));
      expect(tools.lastAnalytics?.granularity, 'monthly');
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
      await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text('Audit Log')));
      await tap(tester, find.byTooltip('Filters'));
      await tap(tester, inSheet(find.byType(DropdownButtonFormField<String>).first));
      await tap(tester, find.text('Post Approved').last);
      expect(tools.lastAuditFilters, {'action': 'POST_APPROVED'});
    });

    testWidgets('new admin screens fit a small phone with large text in dark mode', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1.0
        ..platformDispatcher.textScaleFactorTestValue = 1.3
        ..platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.view.reset);
      addTearDown(tester.view.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(ProviderScope(
        retry: (_, _) => null,
        overrides: signedInOverrides(testAdmin),
        child: const TamilyaApp(),
      ));
      await tester.pumpAndSettle();

      await tap(tester, find.widgetWithText(NavigationDestination, 'Users'));
      expect(tester.takeException(), isNull);
      await tap(tester, find.text('Priya S'));
      await tester.drag(find.byType(ListView).first, const Offset(0, -800));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, find.text('Add user'));
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
      await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text('Analytics')));
      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  });
}
