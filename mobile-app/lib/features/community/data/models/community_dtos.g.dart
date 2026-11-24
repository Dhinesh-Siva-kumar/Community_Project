// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'community_dtos.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CommunityDto _$CommunityDtoFromJson(Map<String, dynamic> json) =>
    _CommunityDto(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      image: json['image'] as String?,
      location: json['location'] as String?,
      country: json['country'] as String?,
      countryId: (json['country_id'] as num?)?.toInt(),
      interestIds: (json['interest_ids'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList(),
      categoryName: json['category_name'] as String?,
      count: json['_count'] == null
          ? null
          : CommunityCountsDto.fromJson(json['_count'] as Map<String, dynamic>),
      isJoined: json['is_joined'] as bool? ?? false,
      isPrivate: json['is_private'] as bool? ?? false,
      isGlobal: json['is_global'] as bool? ?? false,
      communityType: json['community_type'] as String?,
      isDefault: json['is_default'] as bool? ?? false,
      isReadonly: json['is_readonly'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? true,
      modes: (json['community_modes'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      rules: (json['rules'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      createdById: json['created_by_id'] as String?,
      createdBy: json['createdBy'] == null
          ? null
          : CreatorDto.fromJson(json['createdBy'] as Map<String, dynamic>),
      createdAt: json['createdAt'] as String?,
      createdAtRaw: json['created_at'] as String?,
      status: json['status'] as String?,
      rejectionReason: json['rejection_reason'] as String?,
    );

Map<String, dynamic> _$CommunityDtoToJson(_CommunityDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'description': ?instance.description,
      'image': ?instance.image,
      'location': ?instance.location,
      'country': ?instance.country,
      'country_id': ?instance.countryId,
      'interest_ids': ?instance.interestIds,
      'category_name': ?instance.categoryName,
      '_count': ?instance.count,
      'is_joined': instance.isJoined,
      'is_private': instance.isPrivate,
      'is_global': instance.isGlobal,
      'community_type': ?instance.communityType,
      'is_default': instance.isDefault,
      'is_readonly': instance.isReadonly,
      'is_active': instance.isActive,
      'community_modes': ?instance.modes,
      'rules': ?instance.rules,
      'created_by_id': ?instance.createdById,
      'createdBy': ?instance.createdBy,
      'createdAt': ?instance.createdAt,
      'created_at': ?instance.createdAtRaw,
      'status': ?instance.status,
      'rejection_reason': ?instance.rejectionReason,
    };

_CommunityCountsDto _$CommunityCountsDtoFromJson(Map<String, dynamic> json) =>
    _CommunityCountsDto(
      members: (json['members'] as num?)?.toInt() ?? 0,
      posts: (json['posts'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$CommunityCountsDtoToJson(_CommunityCountsDto instance) =>
    <String, dynamic>{'members': instance.members, 'posts': instance.posts};

_CreatorDto _$CreatorDtoFromJson(Map<String, dynamic> json) => _CreatorDto(
  id: json['id'] as String?,
  userName: json['userName'] as String?,
  displayName: json['displayName'] as String?,
);

Map<String, dynamic> _$CreatorDtoToJson(_CreatorDto instance) =>
    <String, dynamic>{
      'id': ?instance.id,
      'userName': ?instance.userName,
      'displayName': ?instance.displayName,
    };

_MemberDto _$MemberDtoFromJson(Map<String, dynamic> json) => _MemberDto(
  id: json['id'] as String,
  joinedAt: json['joinedAt'] as String?,
  user: MemberUserDto.fromJson(json['user'] as Map<String, dynamic>),
);

Map<String, dynamic> _$MemberDtoToJson(_MemberDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'joinedAt': ?instance.joinedAt,
      'user': instance.user,
    };

_MemberUserDto _$MemberUserDtoFromJson(Map<String, dynamic> json) =>
    _MemberUserDto(
      id: json['id'] as String,
      userName: json['userName'] as String?,
      displayName: json['displayName'] as String?,
      avatar: json['avatar'] as String?,
      country: json['country'] as String?,
    );

Map<String, dynamic> _$MemberUserDtoToJson(_MemberUserDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'userName': ?instance.userName,
      'displayName': ?instance.displayName,
      'avatar': ?instance.avatar,
      'country': ?instance.country,
    };
