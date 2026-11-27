import 'package:dio/dio.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/admin_tools/data/admin_tools_repository.dart';
import 'package:tamilya/features/auth/domain/entities/app_user.dart';

import 'helpers/api_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/fixtures.dart';

void main() {
  group('repository', () {
    late ApiHarness api;
    late AdminToolsRepositoryImpl repo;

    setUpAll(() => registerFallbackValue(RequestOptions()));

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
      repo = AdminToolsRepositoryImpl(api.dio);
    });

    test('users list, block/unblock, trust/untrust', () async {
      api
        ..on('GET /users', [
          (200, {
            ...paged([
              {'id': 'u2', 'userName': 'priya', 'displayName': 'Priya', 'role': 'USER', 'email': 'p@x.com',
                'isTrusted': true, 'isBlocked': false, 'profileCompletion': 40, 'createdAt': '2026-10-01T00:00:00.000Z'},
            ]),
            'stats': {'total': 1},
          }),
        ])
        ..on('PUT /users/u2/block', [(200, {})])
        ..on('PUT /users/u2/unblock', [(200, {})])
        ..on('PUT /users/u2/trust', [(200, {})])
        ..on('PUT /users/u2/untrust', [(200, {})]);

      final u = (await repo.users(search: ' pri ', status: 'trusted')).items.single;
      expect(api.requests.last.queryParameters, {'page': 1, 'limit': 20, 'search': 'pri', 'status': 'trusted'});
      expect(u.isTrusted, isTrue);
      expect(u.profileCompletion, 40);

      await repo.setBlocked('u2', true);
      await repo.setBlocked('u2', false);
      await repo.setTrusted('u2', true);
      await repo.setTrusted('u2', false);
      expect(api.requests.skip(1).map((r) => r.path),
          ['/users/u2/block', '/users/u2/unblock', '/users/u2/trust', '/users/u2/untrust']);
    });

    test('communities with approval status and paged audit log', () async {
      api
        ..on('GET /communities', [(200, paged([{'id': 'c1', 'name': 'X', 'status': 'PENDING'}]))])
        ..on('GET /audit-logs', [
          (200, paged([
            {'id': 'l1', 'action': 'USER_BLOCKED', 'resource': 'users', 'metadata': {'targetUser': 'kavi'},
              'createdAt': 'Wed Oct 07 2026 10:00:00 GMT+0530 (India Standard Time)', 'actor': null},
          ])),
        ]);

      final c = (await repo.communities(query: const AdminCommunityQuery(status: 'PENDING'))).items.single;
      expect(api.requests.first.queryParameters['approvalStatus'], 'PENDING,NEEDS_INFO');
      expect(api.requests.first.queryParameters.containsKey('excludeRejected'), isFalse);
      expect(c.status, 'PENDING');

      final log = (await repo.auditLogs(page: 2, filters: {'action': 'USER_BLOCKED'})).items.single;
      expect(api.requests.last.queryParameters, {'page': 2, 'limit': 20, 'action': 'USER_BLOCKED'});
      expect(log.metadata['targetUser'], 'kavi');
      expect(log.createdAt, isNotNull);
    });
  });

  group('screens', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    Future<FakeAdminToolsRepository> pumpAdmin(WidgetTester tester, {AppUser user = testAdmin}) async {
      final tools = FakeAdminToolsRepository();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: signedInOverrides(user, adminTools: tools),
          child: const TamilyaApp(),
        ),
      );
      await tester.pumpAndSettle();
      return tools;
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> openMore(WidgetTester tester, String item) async {
      await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
      await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text(item)));
    }

    testWidgets('users: filter, block with confirmation', (tester) async {
      final tools = await pumpAdmin(tester);
      await tap(tester, find.widgetWithText(NavigationDestination, 'Users'));

      expect(find.text('Priya S'), findsOneWidget);
      expect(find.text('Kavi'), findsOneWidget);
      // Admin rows have no action menu.
      expect(find.byTooltip('Actions'), findsNWidgets(2));

      await tap(tester, find.widgetWithText(ChoiceChip, 'Blocked'));
      expect(find.text('Priya S'), findsNothing);
      expect(tools.calls.last, 'users::blocked');
      await tap(tester, find.widgetWithText(ChoiceChip, 'All'));

      await tap(tester, find.byTooltip('Actions').first);
      await tap(tester, find.text('Block'));
      await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Block')));
      expect(tools.calls.last, 'block:u2:true');
      expect(find.textContaining('Blocked'), findsWidgets);
    });

    testWidgets('community tab: stats, status filters and the admin community page', (tester) async {
      final tools = await pumpAdmin(tester);
      await tap(tester, find.widgetWithText(NavigationDestination, 'Community'));

      // Every status, with web-style labels; rejected hidden by default.
      expect(tools.queries.last['excludeRejected'], 'true');
      expect(find.text('Chennai Tamils'), findsOneWidget);
      expect(find.text('Active'), findsWidgets);
      expect(find.text('Inactive'), findsWidgets);
      expect(find.text('Pending approval'), findsWidgets);
      expect(find.text('All 3'), findsOneWidget);
      expect(find.text('Default'), findsWidgets);

      await tap(tester, find.widgetWithText(ChoiceChip, 'Inactive'));
      expect(tools.queries.last['status'], 'inactive');
      expect(find.text('Trichy Old Boys'), findsOneWidget);
      expect(find.text('Chennai Tamils'), findsNothing);

      await tap(tester, find.widgetWithText(ChoiceChip, 'Pending approval'));
      expect(tools.calls.last, 'communities:PENDING,NEEDS_INFO');

      // Open a community: admin view with Posts / Members / About + edit/delete.
      await tap(tester, find.text('Salem Startups'));
      expect(find.byTooltip('Edit'), findsOneWidget);
      expect(find.byTooltip('Delete'), findsOneWidget);
      expect(find.text('My posts'), findsNothing);
      expect(find.text('New post'), findsNothing);
      await tap(tester, find.text('About'));
      expect(find.text('Owner'), findsOneWidget);
    });

    testWidgets('More: jobs (read-only), audit log, analytics', (tester) async {
      // The audit log is Super Admin only.
      await pumpAdmin(tester, user: testSuperAdmin);

      await openMore(tester, 'Jobs');
      expect(find.text('Delivery Driver'), findsOneWidget);
      expect(find.byTooltip('Save'), findsNothing);
      expect(find.text('Approved'), findsWidgets);
      await tap(tester, find.text('Delivery Driver'));
      expect(find.text('Drive and deliver parcels across Chennai.'), findsOneWidget);
      expect(find.text("I'm interested"), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      await openMore(tester, 'Audit Log');
      expect(find.textContaining('User Blocked', findRichText: true), findsOneWidget);
      expect(find.textContaining('Users · kavi'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await openMore(tester, 'Analytics');
      expect(find.byType(LineChart), findsWidgets);
      expect(find.text('Active today'), findsOneWidget);
    });
  });
}
