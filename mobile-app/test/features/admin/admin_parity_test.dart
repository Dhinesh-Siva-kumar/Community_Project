import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/core/utils/roles.dart';
import 'package:tamilya/features/admin_tools/data/admin_reports_repository.dart';
import 'package:tamilya/features/admin_tools/data/admin_tools_repository.dart';
import 'package:tamilya/features/admin_tools/data/user_export.dart';
import 'package:tamilya/features/admin_tools/presentation/admin_user_screens.dart';
import 'package:tamilya/features/auth/domain/entities/app_user.dart';
import 'package:tamilya/features/reels/data/admin_reels_repository.dart';

import '../../helpers/api_harness.dart';
import '../../helpers/fakes.dart';

const _superAdmin = AppUser(id: 's0', userName: 'root', displayName: 'Root Admin', role: 'SUPER_ADMIN', email: 'root@example.com');

Future<void> _pump(
  WidgetTester tester,
  AppUser user, {
  FakeAdminReelsRepository? reels,
  FakeAdminReportsRepository? reports,
  FakeAdminToolsRepository? tools,
}) async {
  FlutterSecureStorage.setMockInitialValues({});
  tester.view
    ..physicalSize = const Size(800, 2400)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    retry: (_, _) => null,
    overrides: signedInOverrides(user, adminReels: reels, adminReports: reports, adminTools: tools),
    child: const TamilyaApp(),
  ));
  await tester.pumpAndSettle();
}

Future<void> _go(WidgetTester tester, String location) async {
  unawaited(GoRouter.of(tester.element(find.byType(Scaffold).first)).push(location));
  await tester.pumpAndSettle();
}

void main() {
  group('roles', () {
    test('Super Admin is an admin everywhere', () {
      expect(isAdminRole('SUPER_ADMIN'), isTrue);
      expect(isAdminRole('ADMIN'), isTrue);
      expect(isAdminRole('USER'), isFalse);
      expect(_superAdmin.isAdmin, isTrue);
      expect(_superAdmin.isSuperAdmin, isTrue);
      expect(testAdmin.isSuperAdmin, isFalse);
    });

    test('who may manage whom matches the server', () {
      expect(canManageAccount(callerRole: 'ADMIN', targetRole: 'USER'), isTrue);
      expect(canManageAccount(callerRole: 'ADMIN', targetRole: 'ADMIN'), isFalse);
      expect(canManageAccount(callerRole: 'SUPER_ADMIN', targetRole: 'ADMIN'), isTrue);
      expect(canManageAccount(callerRole: 'SUPER_ADMIN', targetRole: 'SUPER_ADMIN'), isFalse);
      expect(canManageAccount(callerRole: 'USER', targetRole: 'USER'), isFalse);

      const admin = AdminUser(id: 'a2', userName: 'x', displayName: 'X', role: 'ADMIN');
      expect(userActionItems(admin, callerRole: 'ADMIN'), isEmpty);
      final items = userActionItems(admin, callerRole: 'SUPER_ADMIN');
      expect(items.map((e) => (e as PopupMenuItem<String>).value), ['block', 'demote', 'reset', 'delete'],
          reason: 'no trust toggle for admin accounts; a super admin may demote this admin');
    });

    test('Super Admin can create admins', () {
      const input = NewUserInput(userName: 'neo', displayName: 'Neo', password: 'password1', role: 'ADMIN');
      expect(input.toJson()['role'], 'ADMIN');
      expect(const NewUserInput(userName: 'a', displayName: 'A', password: 'p').toJson().containsKey('role'), isFalse);
    });
  });

  group('users CSV export', () {
    test('quotes every cell, doubles quotes, keeps Tamil, starts with a BOM', () {
      final csv = buildCsv(['Name', 'Bio'], [
        ['சீதா', 'Says "hi", often'],
      ]);
      expect(csv, '\uFEFF"Name","Bio"\r\n"சீதா","Says ""hi"", often"\r\n');
    });

    test('a row follows the web columns', () {
      final row = userExportRow({
        'id': 'u1', 'displayName': 'Priya', 'userName': 'priya', 'email': null, 'role': 'USER',
        'isBlocked': false, 'isActive': true, 'isTrusted': true, 'interests': ['Music', 'Food'], 'profileCompletion': 80,
      });
      expect(row.length, userExportHeaders.length);
      expect(row.sublist(0, 8), ['u1', 'Priya', 'priya', '', '', 'USER', 'Active', 'Yes']);
      expect(row[12], 'Music; Food');
      expect(userExportRow({'isBlocked': true})[6], 'Blocked');
      expect(userExportRow({'isActive': false})[6], 'Inactive');
    });
  });

  group('admin API', () {
    late ApiHarness api;

    setUpAll(() => registerFallbackValue(RequestOptions()));

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
    });

    test('reels: list filters, moderation and categories', () async {
      final reel = {'id': 'r1', 'status': 'APPROVED', 'user': {'id': 'u', 'userName': 'u'}, 'counts': <String, Object>{}};
      api
        ..on('GET /reels/admin', [(200, {'data': [{...reel, 'pendingReports': 3}], 'total': 1, 'page': 1, 'totalPages': 1})])
        ..on('PUT /reels/r1/reject', [(200, reel)])
        ..on('PUT /reels/r1/feature', [(200, reel)])
        ..on('DELETE /reels/r1', [(200, {'message': 'ok'})])
        ..on('PUT /reels/categories/2', [(200, {'id': 2, 'name': 'Food', 'isActive': false, 'sortOrder': 3})])
        ..on('GET /reels/pending-count', [(200, {'count': 4})]);
      final repo = AdminReelsRepository(api.dio);

      final page = await repo.list(const AdminReelQuery(status: 'REPORTED', search: ' kolam '));
      expect(api.requests.last.queryParameters, {'page': 1, 'limit': 20, 'reported': 'true', 'search': 'kolam'});
      expect(page.items.single.pendingReports, 3);
      await repo.list(const AdminReelQuery());
      expect(api.requests.last.queryParameters['status'], 'PENDING');

      await repo.reject('r1', reason: 'Blurry');
      expect(ApiHarness.bodyOf(api.requests.last), {'reason': 'Blurry'});
      await repo.setFeatured('r1', true);
      expect(ApiHarness.bodyOf(api.requests.last), {'featured': true});
      await repo.remove('r1', reason: 'Copyright');
      expect(ApiHarness.bodyOf(api.requests.last), {'reason': 'Copyright'});

      final c = await repo.updateCategory(2, isActive: false);
      expect(ApiHarness.bodyOf(api.requests.last), {'isActive': false});
      expect((c.isActive, c.sortOrder), (false, 3));
      expect(await repo.pendingCount(), 4);
    });

    test('reports: list paging and resolve', () async {
      api
        ..on('GET /reports', [
          (200, {
            'data': [
              {'id': 'p1', 'targetType': 'USER', 'targetId': 'u2', 'targetLabel': 'Priya', 'reason': 'SPAM', 'status': 'PENDING',
                'reporter': {'id': 'u3', 'displayName': '', 'userName': 'kavi'}},
            ],
            'pagination': {'page': 1, 'limit': 20, 'total': 41, 'totalPages': 3},
          }),
        ])
        ..on('PATCH /reports/p1', [(200, {'message': 'ok'})]);
      final repo = AdminReportsRepository(api.dio);
      final page = await repo.list(const AdminReportQuery(targetType: 'USER'));
      expect(api.requests.last.queryParameters, {'page': 1, 'limit': 20, 'status': 'PENDING', 'targetType': 'USER'});
      expect((page.hasMore, page.items.single.reporterName), (true, 'kavi'));

      await repo.resolve('p1', reviewed: true, note: ' handled ', blockUser: true);
      expect(ApiHarness.bodyOf(api.requests.last), {'status': 'REVIEWED', 'adminNote': 'handled', 'blockTarget': true});
    });

    test('export reads every page of users', () async {
      api.on('GET /users', [
        (200, {'data': [{'id': 'a', 'userName': 'a'}], 'total': 2, 'page': 1, 'totalPages': 2}),
        (200, {'data': [{'id': 'b', 'userName': 'b'}], 'total': 2, 'page': 2, 'totalPages': 2}),
      ]);
      final file = await AdminToolsRepositoryImpl(api.dio).exportUsersCsv();
      expect(file.count, 2);
      expect(api.requests.map((r) => r.queryParameters['page']), [1, 2]);
      expect(String.fromCharCodes(file.bytes), contains('"Display Name"'));
    });

    test('broadcast picks the recipient from what is given', () async {
      api.on('POST /users/broadcast', [(200, {'success': true, 'sent': 7})]);
      final repo = AdminToolsRepositoryImpl(api.dio);
      expect(await repo.broadcast(type: 'COMMUNITY_POST', message: ' Hi all ', role: 'USER'), 7);
      expect(ApiHarness.bodyOf(api.requests.last), {'type': 'COMMUNITY_POST', 'message': 'Hi all', 'recipient': 'role', 'role': 'USER'});
      await repo.broadcast(type: 'COMMUNITY_POST', message: 'Hi', userId: 'u2');
      expect(ApiHarness.bodyOf(api.requests.last)['recipient'], 'user');
    });
  });

  group('admin screens', () {
    testWidgets('a Super Admin lands in the admin app and sees Reels and Reports in More', (tester) async {
      await _pump(tester, _superAdmin);
      expect(find.widgetWithText(NavigationDestination, 'Dashboard'), findsOneWidget);
      await tester.tap(find.widgetWithText(NavigationDestination, 'More'));
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      expect(find.descendant(of: sheet, matching: find.text('Reels')), findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text('Reports')), findsOneWidget);
    });

    testWidgets('reels review: approve a pending reel from its preview', (tester) async {
      final reels = FakeAdminReelsRepository();
      await _pump(tester, testAdmin, reels: reels);
      await _go(tester, '/admin/reels');

      expect(find.text('Kolam at dawn'), findsOneWidget);
      expect(find.text('Pongal song'), findsNothing, reason: 'Pending filter by default');
      expect(find.text('2 reports'), findsOneWidget);

      await tester.tap(find.text('Kolam at dawn'));
      await tester.pumpAndSettle();
      expect(find.text('Review reel'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
      await tester.pumpAndSettle();
      expect(reels.calls, ['approve:r1']);
      expect(find.widgetWithText(OutlinedButton, 'Hide'), findsOneWidget, reason: 'actions follow the new status');

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Kolam at dawn'), findsNothing, reason: 'no longer pending');
    });

    testWidgets('reels review: reject asks for a reason', (tester) async {
      final reels = FakeAdminReelsRepository();
      await _pump(tester, testAdmin, reels: reels);
      await _go(tester, '/admin/reels');
      await tester.tap(find.text('Kolam at dawn'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Reject'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Music not licensed');
      await tester.tap(find.widgetWithText(FilledButton, 'Reject'));
      await tester.pumpAndSettle();
      expect(reels.calls, ['reject:r1:Music not licensed']);
    });

    testWidgets('music and categories tabs: switch a track off, add a category', (tester) async {
      final reels = FakeAdminReelsRepository();
      await _pump(tester, testAdmin, reels: reels);
      await _go(tester, '/admin/reels');

      await tester.tap(find.widgetWithText(Tab, 'Music'));
      await tester.pumpAndSettle();
      expect(find.text('Morning'), findsOneWidget);
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(reels.calls, ['track:t1:false']);

      await tester.tap(find.widgetWithText(Tab, 'Categories'));
      await tester.pumpAndSettle();
      expect(find.text('Dance'), findsOneWidget);
      await tester.tap(find.text('Add category'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Travel');
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
      expect(reels.calls.last, 'addCategory:Travel');
      expect(find.text('Travel'), findsOneWidget);
    });

    testWidgets('reports: mark reviewed and block the member', (tester) async {
      final reports = FakeAdminReportsRepository();
      await _pump(tester, testAdmin, reports: reports);
      await _go(tester, '/admin/reports');

      expect(find.text('Priya S'), findsOneWidget);
      expect(find.text('Harassment'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Mark reviewed').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Also block this member'));
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(FilledButton, 'Mark reviewed')));
      await tester.pumpAndSettle();
      expect(reports.calls, ['resolve:p1:REVIEWED::true']);
      expect(find.text('Priya S'), findsNothing, reason: 'left the Open list');
    });

    testWidgets('Users: more actions open the permissions table and start the export', (tester) async {
      final tools = FakeAdminToolsRepository();
      await _pump(tester, _superAdmin, tools: tools);
      await tester.tap(find.widgetWithText(NavigationDestination, 'Users'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Role permissions'));
      await tester.pumpAndSettle();
      expect(find.text('Manage Admins'), findsOneWidget);
      expect(find.text('Access Admin Panel'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export all users (CSV)'));
      // The system share sheet never answers in tests, so don't wait to settle.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tools.calls, contains('export'));
    });

    testWidgets('Super Admin can pick the Admin role when adding a user; an Admin cannot', (tester) async {
      await _pump(tester, testAdmin);
      await _go(tester, '/admin/users/new');
      expect(find.byType(SegmentedButton<String>), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, _superAdmin);
      await _go(tester, '/admin/users/new');
      expect(find.byType(SegmentedButton<String>), findsOneWidget);
    });
  });
}
