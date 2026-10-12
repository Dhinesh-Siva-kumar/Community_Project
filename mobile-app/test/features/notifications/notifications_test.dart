import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/features/notifications/data/notifications_repository_impl.dart';
import 'package:tamilya/features/notifications/presentation/notification_display.dart';

import '../../helpers/api_harness.dart';
import '../../helpers/fixtures.dart';

void main() {
  group('repository', () {
    late ApiHarness api;
    late NotificationsRepositoryImpl repo;

    setUpAll(() => registerFallbackValue(RequestOptions()));

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
      repo = NotificationsRepositoryImpl(api.dio);
    });

    test('list maps the notification shape', () async {
      api.on('GET /notifications', [
        (200, {
          ...paged([
            {'id': 'n1', 'type': 'NEW_LIKE', 'message': 'Priya and 2 others liked your post',
              'isRead': false, 'count': 3, 'relatedEntityId': 'p1', 'userId': 'u1',
              'createdAt': '2026-10-07T10:00:00.000Z'},
            {'id': 'n2', 'type': 'WELCOME', 'message': 'Welcome!', 'isRead': true, 'count': 1,
              'userId': 'u1', 'createdAt': '2026-10-01T10:00:00.000Z'},
          ]),
          'totalPages': 2,
        }),
      ]);

      final page = await repo.list();

      expect(api.request('GET /notifications').queryParameters, {'page': 1, 'limit': 20});
      expect(page.hasMore, isTrue);
      expect(page.items.first.count, 3);
      expect(page.items.first.relatedEntityId, 'p1');
      expect(page.items.first.isRead, isFalse);
      expect(page.items.last.relatedEntityId, isNull);
      expect(page.items.last.isRead, isTrue);
    });

    test('mark read and mark all read', () async {
      api
        ..on('PUT /notifications/n1/read', [(200, {'id': 'n1', 'isRead': true})])
        ..on('PUT /notifications/read-all', [(200, {'message': 'All notifications marked as read'})]);

      await repo.markRead('n1');
      await repo.markAllRead();
      expect(api.requests.map((r) => '${r.method} ${r.path}'),
          ['PUT /notifications/n1/read', 'PUT /notifications/read-all']);
    });
  });

  group('route', () {
    String? r(String type, [String? id = 'x1', bool admin = false]) =>
        NotificationDisplay.route(type, id, isAdmin: admin);

    test('post notifications open the post', () {
      for (final t in ['POST_APPROVED', 'POST_REJECTED', 'NEW_LIKE', 'NEW_COMMENT', 'COMMUNITY_POST']) {
        expect(r(t), '/posts/x1', reason: t);
      }
    });

    test('community notifications open the community for users', () {
      expect(r('COMMUNITY_APPROVED'), '/community/x1');
      expect(r('COMMUNITY_MEMBER_JOINED'), '/community/x1');
      expect(r('COMMUNITY_REJECTED'), isNull);
    });

    test('pending notifications send admins to the right approval queue', () {
      expect(r('POST_PENDING', 'x1', true), '/admin/approval?tab=posts');
      expect(r('COMMUNITY_PENDING', 'x1', true), '/admin/approval?tab=communities');
      expect(r('JOB_PENDING', 'x1', true), '/admin/approval?tab=jobs');
      expect(r('EVENT_PENDING', 'x1', true), '/admin/approval?tab=events');
      expect(r('POST_PENDING'), isNull);
    });

    test('nothing to open without an id or for other types', () {
      expect(r('POST_APPROVED', null), isNull);
      expect(r('WELCOME'), isNull);
      expect(r('JOB_APPROVED'), isNull);
    });
  });
}
