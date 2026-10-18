import '../entities/admin_entities.dart';

/// Admin console data. Every method throws `ApiException` unless noted.
abstract interface class AdminDashboardRepository {
  Future<AdminStats> getStats();

  /// Daily counts between [from] and [to] (inclusive, at most 90 days).
  Future<GrowthChart> getGrowth({required DateTime from, required DateTime to});

  Future<CommunityAnalytics> getCommunityAnalytics();

  Future<List<AuditLogEntry>> getRecentAuditLogs({int limit = 5});

  /// Sum of every approval queue (posts, communities, businesses, jobs,
  /// events, students). Never throws: a queue that fails to load counts as 0.
  Future<int> getPendingApprovalTotal();
}
