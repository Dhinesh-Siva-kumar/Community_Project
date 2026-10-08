import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/utils/date_utils.dart';
import '../../domain/entities/admin_entities.dart';

part 'admin_dtos.freezed.dart';
part 'admin_dtos.g.dart';

/// `getDashboardStats()` admin branch in backend users.service.ts.
@freezed
abstract class AdminStatsDto with _$AdminStatsDto {
  const factory AdminStatsDto({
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
    @Default([]) List<ActivityItemDto> recentActivity,
    @Default([]) List<NewMemberDto> newestUsers,
  }) = _AdminStatsDto;

  factory AdminStatsDto.fromJson(Map<String, dynamic> json) => _$AdminStatsDtoFromJson(json);

  const AdminStatsDto._();

  AdminStats toEntity() => AdminStats(
        totalUsers: totalUsers,
        totalCommunities: totalCommunities,
        totalPosts: totalPosts,
        totalBusinesses: totalBusinesses,
        totalEvents: totalEvents,
        totalJobs: totalJobs,
        totalStudents: totalStudents,
        pendingPosts: pendingPosts,
        pendingCommunityApproval: pendingCommunityApproval,
        pendingBusinessVerification: pendingBusinessVerification,
        pendingJobApproval: pendingJobApproval,
        pendingEventApproval: pendingEventApproval,
        pendingStudentVerification: pendingStudentVerification,
        activeToday: activeToday,
        activeWeek: activeWeek,
        activeMonth: activeMonth,
        recentActivity: recentActivity.map((a) => a.toEntity()).toList(),
        newestUsers: newestUsers.map((u) => u.toEntity()).toList(),
      );
}

@freezed
abstract class ActivityItemDto with _$ActivityItemDto {
  const factory ActivityItemDto({
    @Default('') String type,
    @Default('') String message,
    String? userName,
    String? createdAt,
  }) = _ActivityItemDto;

  factory ActivityItemDto.fromJson(Map<String, dynamic> json) =>
      _$ActivityItemDtoFromJson(json);

  const ActivityItemDto._();

  ActivityItem toEntity() => ActivityItem(
        type: type,
        message: message,
        userName: userName,
        createdAt: parseServerDate(createdAt),
      );
}

@freezed
abstract class NewMemberDto with _$NewMemberDto {
  const factory NewMemberDto({
    required String id,
    String? displayName,
    String? userName,
    String? createdAt,
  }) = _NewMemberDto;

  factory NewMemberDto.fromJson(Map<String, dynamic> json) => _$NewMemberDtoFromJson(json);

  const NewMemberDto._();

  NewMember toEntity() => NewMember(
        id: id,
        displayName: displayName ?? '',
        userName: userName ?? '',
        createdAt: parseServerDate(createdAt),
      );
}

/// `getChartData()` in backend users.service.ts.
@freezed
abstract class GrowthChartDto with _$GrowthChartDto {
  const factory GrowthChartDto({
    @Default([]) List<String> labels,
    @Default([]) List<int> users,
    @Default([]) List<int> communities,
    @Default([]) List<int> posts,
    @Default(0) int eventsUpcoming,
    @Default(0) int eventsPast30d,
    @Default(0) int businessActive,
    @Default(0) int businessTotal,
    @Default(0) int jobActive,
    @Default(0) int jobTotal,
  }) = _GrowthChartDto;

  factory GrowthChartDto.fromJson(Map<String, dynamic> json) => _$GrowthChartDtoFromJson(json);

  const GrowthChartDto._();

  GrowthChart toEntity() => GrowthChart(
        labels: [for (final l in labels) parseServerDate(l) ?? DateTime(1970)],
        users: users,
        communities: communities,
        posts: posts,
        eventsUpcoming: eventsUpcoming,
        eventsPast30d: eventsPast30d,
        businessActive: businessActive,
        businessTotal: businessTotal,
        jobActive: jobActive,
        jobTotal: jobTotal,
      );
}

/// `GET /communities/analytics` → `{ total, global, private, default, totalMembers }`.
@freezed
abstract class CommunityAnalyticsDto with _$CommunityAnalyticsDto {
  const factory CommunityAnalyticsDto({
    @Default(0) int total,
    @Default(0) int totalMembers,
  }) = _CommunityAnalyticsDto;

  factory CommunityAnalyticsDto.fromJson(Map<String, dynamic> json) =>
      _$CommunityAnalyticsDtoFromJson(json);

  const CommunityAnalyticsDto._();

  CommunityAnalytics toEntity() => CommunityAnalytics(total: total, totalMembers: totalMembers);
}

/// `listAuditLogs()` row in backend services/audit.service.ts. `createdAt`
/// is JS `Date.toString()` text there, hence the lenient date parser.
@freezed
abstract class AuditLogDto with _$AuditLogDto {
  const factory AuditLogDto({
    required String id,
    @Default('') String action,
    String? resource,
    String? resourceId,
    Object? metadata,
    String? createdAt,
    AuditActorDto? actor,
  }) = _AuditLogDto;

  factory AuditLogDto.fromJson(Map<String, dynamic> json) => _$AuditLogDtoFromJson(json);

  const AuditLogDto._();

  AuditLogEntry toEntity() => AuditLogEntry(
        id: id,
        action: action,
        resource: resource,
        resourceId: resourceId,
        // Stored as JSON; a value the server couldn't parse arrives as a string.
        metadata: metadata is Map<String, dynamic> ? metadata! as Map<String, dynamic> : const {},
        createdAt: parseServerDate(createdAt),
        actor: actor?.toEntity(),
      );
}

@freezed
abstract class AuditActorDto with _$AuditActorDto {
  const factory AuditActorDto({
    required String id,
    String? displayName,
    String? userName,
    String? avatar,
  }) = _AuditActorDto;

  factory AuditActorDto.fromJson(Map<String, dynamic> json) => _$AuditActorDtoFromJson(json);

  const AuditActorDto._();

  AuditActor toEntity() => AuditActor(
        id: id,
        displayName: displayName ?? '',
        userName: userName ?? '',
        avatar: avatar,
      );
}
