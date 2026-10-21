import 'package:freezed_annotation/freezed_annotation.dart';

part 'admin_entities.freezed.dart';

/// `GET /users/dashboard` for an ADMIN.
@freezed
abstract class AdminStats with _$AdminStats {
  const factory AdminStats({
    @Default(0) int totalUsers,
    @Default(0) int totalCommunities,
    @Default(0) int totalPosts,
    @Default(0) int totalBusinesses,
    @Default(0) int totalEvents,
    @Default(0) int totalJobs,
    @Default(0) int totalStudents,
    @Default(0) int pendingPosts,
    @Default(0) int pendingCommunityApproval,
    @Default(0) int pendingBusinessVerification,
    @Default(0) int pendingJobApproval,
    @Default(0) int pendingEventApproval,
    @Default(0) int pendingStudentVerification,
    @Default(0) int activeToday,
    @Default(0) int activeWeek,
    @Default(0) int activeMonth,
    @Default([]) List<ActivityItem> recentActivity,
    @Default([]) List<NewMember> newestUsers,
  }) = _AdminStats;

  const AdminStats._();

  /// Everything waiting in an approval queue (the hero's "awaiting review").
  int get pendingTotal =>
      pendingCommunityApproval +
      pendingBusinessVerification +
      pendingJobApproval +
      pendingPosts +
      pendingEventApproval +
      pendingStudentVerification;
}

/// One entry of the "Recent Activity" timeline.
@freezed
abstract class ActivityItem with _$ActivityItem {
  const factory ActivityItem({
    required String type,
    required String message,
    String? userName,
    DateTime? createdAt,
  }) = _ActivityItem;
}

@freezed
abstract class NewMember with _$NewMember {
  const factory NewMember({
    required String id,
    required String displayName,
    required String userName,
    DateTime? createdAt,
  }) = _NewMember;

  const NewMember._();

  String get name => displayName.isNotEmpty ? displayName : userName;
}

/// `GET /users/charts` — one value per day in [labels].
@freezed
abstract class GrowthChart with _$GrowthChart {
  const factory GrowthChart({
    @Default([]) List<DateTime> labels,
    @Default([]) List<int> users,
    @Default([]) List<int> communities,
    @Default([]) List<int> posts,
    @Default(0) int eventsUpcoming,
    @Default(0) int eventsPast30d,
    @Default(0) int businessActive,
    @Default(0) int businessTotal,
    @Default(0) int jobActive,
    @Default(0) int jobTotal,
  }) = _GrowthChart;
}

/// `GET /communities/analytics`.
@freezed
abstract class CommunityAnalytics with _$CommunityAnalytics {
  const factory CommunityAnalytics({
    @Default(0) int total,
    @Default(0) int totalMembers,
  }) = _CommunityAnalytics;
}

@freezed
abstract class AuditActor with _$AuditActor {
  const factory AuditActor({
    required String id,
    @Default('') String displayName,
    @Default('') String userName,
    String? avatar,
  }) = _AuditActor;

  const AuditActor._();

  String get name => displayName.isNotEmpty ? displayName : userName;
}

/// One row of `GET /users/audit-logs`.
@freezed
abstract class AuditLogEntry with _$AuditLogEntry {
  const factory AuditLogEntry({
    required String id,
    required String action,
    String? resource,
    String? resourceId,
    @Default({}) Map<String, Object?> metadata,
    DateTime? createdAt,
    AuditActor? actor,
  }) = _AuditLogEntry;
}

/// Growth chart presets. `daysBack` counts back from today, inclusive, like
/// the web's 7D / 30D / 90D buttons (the backend caps a range at 90 days).
enum ChartRange {
  d7('7D', 6),
  d30('30D', 29),
  d90('90D', 89);

  const ChartRange(this.label, this.daysBack);
  final String label;
  final int daysBack;
}
