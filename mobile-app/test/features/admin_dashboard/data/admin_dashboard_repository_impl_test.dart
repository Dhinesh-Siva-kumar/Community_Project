import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/features/admin_dashboard/data/datasources/admin_dashboard_remote_data_source.dart';
import 'package:tamilya/features/admin_dashboard/data/repositories/admin_dashboard_repository_impl.dart';

import '../../../helpers/api_harness.dart';
import '../../../helpers/fixtures.dart';

void main() {
  late ApiHarness api;
  late AdminDashboardRepositoryImpl repo;

  setUpAll(() => registerFallbackValue(RequestOptions()));

  setUp(() async {
    api = ApiHarness();
    await api.signIn();
    repo = AdminDashboardRepositoryImpl(AdminDashboardRemoteDataSource(api.dio));
  });

  test('admin stats, activity and newest users', () async {
    api.on('GET /users/dashboard', [(200, adminStatsJson())]);

    final s = await repo.getStats();

    expect(s.totalUsers, 120);
    expect(s.pendingTotal, 2 + 1 + 3); // posts + business + communities
    expect(s.recentActivity.map((a) => a.type), ['user', 'job']);
    expect(s.newestUsers.single.name, 'Arun K');
  });

  test('growth chart sends YYYY-MM-DD bounds and parses day labels', () async {
    api.on('GET /users/charts', [
      (200, {
        'labels': ['2026-10-06', '2026-10-07'],
        'users': [1, 2],
        'communities': [0, 1],
        'posts': [3, 0],
        'eventsUpcoming': 4,
        'eventsPast30d': 2,
        'businessActive': 5,
        'businessTotal': 8,
        'jobActive': 1,
        'jobTotal': 2,
      }),
    ]);

    final chart = await repo.getGrowth(from: DateTime(2026, 9, 9), to: DateTime(2026, 10, 7, 18));

    expect(api.request('GET /users/charts').queryParameters, {'from': '2026-09-09', 'to': '2026-10-07'});
    expect(chart.labels, [DateTime(2026, 10, 6), DateTime(2026, 10, 7)]);
    expect(chart.users, [1, 2]);
    expect(chart.eventsUpcoming, 4);
  });

  test('community analytics ignores the reserved-word keys it does not need', () async {
    api.on('GET /communities/analytics', [
      (200, {'total': 10, 'global': 4, 'private': 2, 'default': 1, 'totalMembers': 230}),
    ]);
    final a = await repo.getCommunityAnalytics();
    expect(a.total, 10);
    expect(a.totalMembers, 230);
  });

  test('audit logs: JS Date.toString() timestamps, string metadata, no actor', () async {
    api.on('GET /users/audit-logs', [
      (200, paged([
        {'id': 'l1', 'action': 'POST_APPROVED', 'resource': 'posts', 'resourceId': 'p1',
          'metadata': {'title': 'Lost cat'},
          'createdAt': 'Wed Oct 07 2026 10:00:00 GMT+0530 (India Standard Time)',
          'actor': {'id': 'a1', 'displayName': 'Boss', 'userName': 'boss', 'avatar': null}},
        {'id': 'l2', 'action': 'SYSTEM_TASK', 'resource': null, 'resourceId': null,
          'metadata': 'not-json', 'createdAt': 'garbage', 'actor': null},
      ])),
    ]);

    final logs = await repo.getRecentAuditLogs();

    expect(api.request('GET /users/audit-logs').queryParameters['limit'], 5);
    expect(logs.first.createdAt!.toUtc(), DateTime.utc(2026, 10, 7, 4, 30));
    expect(logs.first.metadata['title'], 'Lost cat');
    expect(logs.first.actor?.name, 'Boss');
    expect(logs.last.metadata, isEmpty);
    expect(logs.last.createdAt, isNull);
    expect(logs.last.actor, isNull);
  });

  test('pending approval total sums every queue; a failing queue counts as 0', () async {
    api
      ..on('GET /posts/pending-count', [(200, {'count': 2})])
      ..on('GET /communities/pending-count', [(200, {'count': 3})])
      ..on('GET /business/pending-count', [(200, {'count': 1, 'critical': 0})])
      ..on('GET /jobs/pending-count', [(500, {'statusCode': 500, 'message': 'boom'})])
      ..on('GET /events/pending-count', [(200, {'count': 0})])
      ..on('GET /student-connect/verification-queue-count', [(200, {'count': 4, 'mentorCount': 9})]);

    expect(await repo.getPendingApprovalTotal(), 10);
  });
}
