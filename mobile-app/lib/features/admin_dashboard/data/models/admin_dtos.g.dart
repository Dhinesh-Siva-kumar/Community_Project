// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'admin_dtos.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_AdminStatsDto _$AdminStatsDtoFromJson(Map<String, dynamic> json) =>
    _AdminStatsDto(
      totalUsers: (json['totalUsers'] as num?)?.toInt() ?? 0,
      totalCommunities: (json['totalCommunities'] as num?)?.toInt() ?? 0,
      totalPosts: (json['totalPosts'] as num?)?.toInt() ?? 0,
      totalBusinesses: (json['totalBusinesses'] as num?)?.toInt() ?? 0,
      totalEvents: (json['totalEvents'] as num?)?.toInt() ?? 0,
      totalJobs: (json['totalJobs'] as num?)?.toInt() ?? 0,
      totalStudents: (json['totalStudents'] as num?)?.toInt() ?? 0,
      pendingPosts: (json['pendingPosts'] as num?)?.toInt() ?? 0,
      pendingCommunityApproval:
          (json['pendingCommunityApproval'] as num?)?.toInt() ?? 0,
      pendingBusinessVerification:
          (json['pendingBusinessVerification'] as num?)?.toInt() ?? 0,
      pendingJobApproval: (json['pendingJobApproval'] as num?)?.toInt() ?? 0,
      pendingEventApproval:
          (json['pendingEventApproval'] as num?)?.toInt() ?? 0,
      pendingStudentVerification:
          (json['pendingStudentVerification'] as num?)?.toInt() ?? 0,
      activeToday: (json['activeToday'] as num?)?.toInt() ?? 0,
      activeWeek: (json['activeWeek'] as num?)?.toInt() ?? 0,
      activeMonth: (json['activeMonth'] as num?)?.toInt() ?? 0,
      recentActivity:
          (json['recentActivity'] as List<dynamic>?)
              ?.map((e) => ActivityItemDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      newestUsers:
          (json['newestUsers'] as List<dynamic>?)
              ?.map((e) => NewMemberDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );

Map<String, dynamic> _$AdminStatsDtoToJson(_AdminStatsDto instance) =>
    <String, dynamic>{
      'totalUsers': instance.totalUsers,
      'totalCommunities': instance.totalCommunities,
      'totalPosts': instance.totalPosts,
      'totalBusinesses': instance.totalBusinesses,
      'totalEvents': instance.totalEvents,
      'totalJobs': instance.totalJobs,
      'totalStudents': instance.totalStudents,
      'pendingPosts': instance.pendingPosts,
      'pendingCommunityApproval': instance.pendingCommunityApproval,
      'pendingBusinessVerification': instance.pendingBusinessVerification,
      'pendingJobApproval': instance.pendingJobApproval,
      'pendingEventApproval': instance.pendingEventApproval,
      'pendingStudentVerification': instance.pendingStudentVerification,
      'activeToday': instance.activeToday,
      'activeWeek': instance.activeWeek,
      'activeMonth': instance.activeMonth,
      'recentActivity': instance.recentActivity,
      'newestUsers': instance.newestUsers,
    };

_ActivityItemDto _$ActivityItemDtoFromJson(Map<String, dynamic> json) =>
    _ActivityItemDto(
      type: json['type'] as String? ?? '',
      message: json['message'] as String? ?? '',
      userName: json['userName'] as String?,
      createdAt: json['createdAt'] as String?,
    );

Map<String, dynamic> _$ActivityItemDtoToJson(_ActivityItemDto instance) =>
    <String, dynamic>{
      'type': instance.type,
      'message': instance.message,
      'userName': ?instance.userName,
      'createdAt': ?instance.createdAt,
    };

_NewMemberDto _$NewMemberDtoFromJson(Map<String, dynamic> json) =>
    _NewMemberDto(
      id: json['id'] as String,
      displayName: json['displayName'] as String?,
      userName: json['userName'] as String?,
      createdAt: json['createdAt'] as String?,
    );

Map<String, dynamic> _$NewMemberDtoToJson(_NewMemberDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'displayName': ?instance.displayName,
      'userName': ?instance.userName,
      'createdAt': ?instance.createdAt,
    };

_GrowthChartDto _$GrowthChartDtoFromJson(Map<String, dynamic> json) =>
    _GrowthChartDto(
      labels:
          (json['labels'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      users:
          (json['users'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [],
      communities:
          (json['communities'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [],
      posts:
          (json['posts'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [],
      eventsUpcoming: (json['eventsUpcoming'] as num?)?.toInt() ?? 0,
      eventsPast30d: (json['eventsPast30d'] as num?)?.toInt() ?? 0,
      businessActive: (json['businessActive'] as num?)?.toInt() ?? 0,
      businessTotal: (json['businessTotal'] as num?)?.toInt() ?? 0,
      jobActive: (json['jobActive'] as num?)?.toInt() ?? 0,
      jobTotal: (json['jobTotal'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$GrowthChartDtoToJson(_GrowthChartDto instance) =>
    <String, dynamic>{
      'labels': instance.labels,
      'users': instance.users,
      'communities': instance.communities,
      'posts': instance.posts,
      'eventsUpcoming': instance.eventsUpcoming,
      'eventsPast30d': instance.eventsPast30d,
      'businessActive': instance.businessActive,
      'businessTotal': instance.businessTotal,
      'jobActive': instance.jobActive,
      'jobTotal': instance.jobTotal,
    };

_CommunityAnalyticsDto _$CommunityAnalyticsDtoFromJson(
  Map<String, dynamic> json,
) => _CommunityAnalyticsDto(
  total: (json['total'] as num?)?.toInt() ?? 0,
  totalMembers: (json['totalMembers'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$CommunityAnalyticsDtoToJson(
  _CommunityAnalyticsDto instance,
) => <String, dynamic>{
  'total': instance.total,
  'totalMembers': instance.totalMembers,
};

_AuditLogDto _$AuditLogDtoFromJson(Map<String, dynamic> json) => _AuditLogDto(
  id: json['id'] as String,
  action: json['action'] as String? ?? '',
  resource: json['resource'] as String?,
  resourceId: json['resourceId'] as String?,
  metadata: json['metadata'],
  createdAt: json['createdAt'] as String?,
  actor: json['actor'] == null
      ? null
      : AuditActorDto.fromJson(json['actor'] as Map<String, dynamic>),
);

Map<String, dynamic> _$AuditLogDtoToJson(_AuditLogDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'action': instance.action,
      'resource': ?instance.resource,
      'resourceId': ?instance.resourceId,
      'metadata': ?instance.metadata,
      'createdAt': ?instance.createdAt,
      'actor': ?instance.actor,
    };

_AuditActorDto _$AuditActorDtoFromJson(Map<String, dynamic> json) =>
    _AuditActorDto(
      id: json['id'] as String,
      displayName: json['displayName'] as String?,
      userName: json['userName'] as String?,
      avatar: json['avatar'] as String?,
    );

Map<String, dynamic> _$AuditActorDtoToJson(_AuditActorDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'displayName': ?instance.displayName,
      'userName': ?instance.userName,
      'avatar': ?instance.avatar,
    };
