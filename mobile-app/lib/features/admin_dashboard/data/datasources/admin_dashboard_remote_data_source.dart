import 'package:dio/dio.dart';

import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/json_utils.dart';
import '../models/admin_dtos.dart';

/// HTTP wrapper for the admin dashboard (ADMIN-only endpoints). Throws `ApiException`.
class AdminDashboardRemoteDataSource {
  AdminDashboardRemoteDataSource(this._dio);

  final Dio _dio;

  /// The queues the web Approval page shows, keyed by their URL segment.
  static const approvalQueues = ['posts', 'communities', 'business', 'jobs', 'events'];

  Future<AdminStatsDto> stats() => guardApi(() async {
        final res = await _dio.get<Object?>(ApiEndpoints.usersDashboard);
        return AdminStatsDto.fromJson(jsonObject(res.data));
      });

  /// [from] / [to] are `YYYY-MM-DD`.
  Future<GrowthChartDto> charts({required String from, required String to}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(
          ApiEndpoints.usersCharts,
          queryParameters: {'from': from, 'to': to},
        );
        return GrowthChartDto.fromJson(jsonObject(res.data));
      });

  Future<CommunityAnalyticsDto> communityAnalytics() => guardApi(() async {
        final res = await _dio.get<Object?>(ApiEndpoints.communityAnalytics);
        return CommunityAnalyticsDto.fromJson(jsonObject(res.data));
      });

  Future<List<AuditLogDto>> auditLogs({required int limit}) => guardApi(() async {
        final res = await _dio.get<Object?>(
          ApiEndpoints.auditLogs,
          // Staff actions only, sign-in/out excluded (server-side `scope=admin`).
          queryParameters: {'limit': limit, 'scope': 'admin'},
        );
        return parseDataList(res.data, AuditLogDto.fromJson);
      });

  Future<int> pendingCount(String queue) => guardApi(() async {
        final res = await _dio.get<Object?>(ApiEndpoints.pendingCount(queue));
        return parseCount(res.data);
      });

  Future<int> studentQueueCount() => guardApi(() async {
        final res = await _dio.get<Object?>(ApiEndpoints.studentVerificationQueueCount);
        return parseCount(res.data);
      });
}
