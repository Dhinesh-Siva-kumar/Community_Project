import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/utils/date_utils.dart';
import '../../domain/entities/admin_entities.dart';
import '../../domain/repositories/admin_dashboard_repository.dart';
import '../datasources/admin_dashboard_remote_data_source.dart';

class AdminDashboardRepositoryImpl implements AdminDashboardRepository {
  AdminDashboardRepositoryImpl(this._remote);

  final AdminDashboardRemoteDataSource _remote;

  @override
  Future<AdminStats> getStats() async => (await _remote.stats()).toEntity();

  @override
  Future<GrowthChart> getGrowth({required DateTime from, required DateTime to}) async =>
      (await _remote.charts(from: isoDate(from), to: isoDate(to))).toEntity();

  @override
  Future<CommunityAnalytics> getCommunityAnalytics() async =>
      (await _remote.communityAnalytics()).toEntity();

  @override
  Future<List<AuditLogEntry>> getRecentAuditLogs({int limit = 5}) async =>
      (await _remote.auditLogs(limit: limit)).map((d) => d.toEntity()).toList();

  @override
  Future<int> getPendingApprovalTotal() async {
    Future<int> orZero(Future<int> count) => count.catchError((Object _) => 0, test: (e) => e is ApiException);

    final counts = await Future.wait([
      for (final q in AdminDashboardRemoteDataSource.approvalQueues) orZero(_remote.pendingCount(q)),
      orZero(_remote.studentQueueCount()),
    ]);
    return counts.fold<int>(0, (sum, c) => sum + c);
  }
}

final adminDashboardRepositoryProvider = Provider<AdminDashboardRepository>((ref) {
  return AdminDashboardRepositoryImpl(AdminDashboardRemoteDataSource(ref.watch(dioProvider)));
});
