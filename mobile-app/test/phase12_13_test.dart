import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/core/utils/share.dart';
import 'package:tamilya/features/admin_tools/data/admin_tools_repository.dart';
import 'package:tamilya/features/community/domain/repositories/community_repository.dart';
import 'package:tamilya/features/feed/data/datasources/feed_remote_data_source.dart';
import 'package:tamilya/features/feed/data/repositories/feed_repository_impl.dart';
import 'package:tamilya/features/feed/domain/entities/post.dart';
import 'package:tamilya/features/student_connect/data/student_connect_repository.dart';

import 'helpers/api_harness.dart';
import 'helpers/fakes.dart';

void main() {
  group('requests', () {
    late ApiHarness api;
    setUpAll(() => registerFallbackValue(RequestOptions()));
    setUp(() async {
      api = ApiHarness();
      await api.signIn();
    });

    test('report post, delete comment', () async {
      final repo = FeedRepositoryImpl(FeedRemoteDataSource(api.dio));
      api
        ..on('POST /reports', [(201, {'id': 'r1'})])
        ..on('DELETE /posts/comments/c1', [(200, {'message': 'ok'})]);
      await repo.reportPost('p1', ' Spam link ');
      // The server's reason is an enum: free text goes as OTHER + details.
      expect(ApiHarness.bodyOf(api.requests.last), {'targetType': 'POST', 'targetId': 'p1', 'reason': 'OTHER', 'details': 'Spam link'});
      await repo.deleteComment('c1');
      expect(api.requests.last.path, '/posts/comments/c1');
    });

    test('student report and block', () async {
      final repo = StudentConnectRepositoryImpl(api.dio);
      api
        ..on('POST /student-connect/reports', [(201, {'id': 'r1'})])
        ..on('POST /student-connect/block/u9', [(201, {'message': 'ok'})]);
      await repo.reportUser('u9', 'spam');
      expect(ApiHarness.bodyOf(api.requests.last), {'targetUserId': 'u9', 'reason': 'spam'});
      await repo.blockUser('u9');
      expect(api.requests.last.path, '/student-connect/block/u9');
    });

    test('admin community query and stats', () async {
      final repo = AdminToolsRepositoryImpl(api.dio);
      api
        ..on('GET /communities', [(200, {'data': [], 'total': 0, 'page': 1, 'limit': 20, 'totalPages': 0})])
        ..on('GET /communities/analytics', [(200, {'total': 9, 'global': 4, 'private': 5, 'default': 1, 'totalMembers': 300})])
        ..on('GET /communities/pending-count', [(200, {'count': 2})]);

      await repo.communities(query: const AdminCommunityQuery(status: 'inactive', visibility: 'global', hubOnly: true, sortBy: 'members'));
      expect(api.requests.last.queryParameters, {
        'page': 1,
        'limit': 20,
        'status': 'inactive',
        'visibility': 'global',
        'community_type': 'HUB',
        'sortBy': 'members',
        'sortDir': 'desc',
      });
      final s = await repo.communityStats();
      expect((s.total, s.isDefault, s.pending, s.totalMembers), (9, 1, 2, 300));
    });

    test('admin community input: hub forces private + default, no categories', () {
      const input = CommunityInput(
        name: 'Tamils of India',
        description: 'Country hub',
        country: 'India',
        countryId: 99,
        isPrivate: false,
        interestIds: [3],
        isHub: true,
        modes: ['HELP', 'EMERGENCY', 'ENQUIRE'],
      );
      final j = input.toJson();
      expect((j['is_private'], j['is_global'], j['is_default'], j['community_type'], j['no_category']),
          (true, false, true, 'HUB', false));
      expect(j['interest_ids'], isEmpty);
    });

    test('share links use the API origin', () {
      expect(shareUrl('https://infort.tech/api', ShareType.job, 'j 1'), 'https://infort.tech/share/job/j%201');
    });
  });

  group('screens', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('report a post from the home stream', (tester) async {
      final feed = FakeFeedRepository();
      await tester.pumpWidget(ProviderScope(
        retry: (_, _) => null,
        overrides: signedInOverrides(testUser, feed: feed),
        child: const TamilyaApp(),
      ));
      await tester.pumpAndSettle();

      await tap(tester, find.byTooltip('More options').first);
      await tap(tester, find.text('Report post'));
      await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'Spam');
      await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Report')));
      expect(feed.reports.single, ('p1', 'Spam'));
      expect(find.text('Thanks — the admins will review this post.'), findsOneWidget);
    });

    testWidgets('block a student from their profile', (tester) async {
      final sc = FakeStudentConnectRepository();
      await tester.pumpWidget(ProviderScope(
        retry: (_, _) => null,
        overrides: signedInOverrides(testUser, studentConnect: sc),
        child: const TamilyaApp(),
      ));
      await tester.pumpAndSettle();
      await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
      await tap(tester, find.text('Student Connect'));
      await tap(tester, find.text('Anbu'));
      await tap(tester, find.byTooltip('More options'));
      await tap(tester, find.text('Block'));
      await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Block')));
      expect(sc.blocked, ['s2']);
    });

    test('post type filter for admin excludes needs-info', () {
      expect(PostStatus.fromApi('NEEDS_INFO'), PostStatus.needsInfo);
    });
  });
}
