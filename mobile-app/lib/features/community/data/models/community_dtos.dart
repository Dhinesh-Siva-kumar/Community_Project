import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/utils/date_utils.dart';
import '../../domain/entities/community.dart';

part 'community_dtos.freezed.dart';
part 'community_dtos.g.dart';

/// A `communities` row as the API returns it: raw snake_case columns plus
/// `category_name`, `_count`, `is_joined` and a camelCase `createdBy`.
@freezed
abstract class CommunityDto with _$CommunityDto {
  const factory CommunityDto({
    required String id,
    @Default('') String name,
    String? description,
    String? image,
    String? location,
    String? country,
    @JsonKey(name: 'country_id') int? countryId,
    @JsonKey(name: 'interest_ids') List<int>? interestIds,
    @JsonKey(name: 'category_name') String? categoryName,
    @JsonKey(name: '_count') CommunityCountsDto? count,
    @JsonKey(name: 'is_joined') @Default(false) bool isJoined,
    @JsonKey(name: 'is_private') @Default(false) bool isPrivate,
    @JsonKey(name: 'is_global') @Default(false) bool isGlobal,
    @JsonKey(name: 'community_type') String? communityType,
    @JsonKey(name: 'is_default') @Default(false) bool isDefault,
    @JsonKey(name: 'is_readonly') @Default(false) bool isReadonly,
    @JsonKey(name: 'is_active') @Default(true) bool isActive,
    @JsonKey(name: 'community_modes') List<String>? modes,
    List<String>? rules,
    @JsonKey(name: 'created_by_id') String? createdById,
    CreatorDto? createdBy,
    String? createdAt,
    @JsonKey(name: 'created_at') String? createdAtRaw,
    String? status,
    @JsonKey(name: 'rejection_reason') String? rejectionReason,
  }) = _CommunityDto;

  factory CommunityDto.fromJson(Map<String, dynamic> json) => _$CommunityDtoFromJson(json);

  const CommunityDto._();

  Community toEntity() => Community(
        id: id,
        name: name,
        description: description ?? '',
        image: image,
        location: location,
        country: country,
        countryId: countryId,
        interestIds: interestIds ?? const [],
        categoryName: categoryName,
        memberCount: count?.members ?? 0,
        postCount: count?.posts ?? 0,
        isJoined: isJoined,
        isPrivate: isPrivate,
        isGlobal: isGlobal,
        isHub: communityType == 'HUB',
        modes: modes ?? const [],
        rules: [for (final r in rules ?? const <String>[]) if (r.trim().isNotEmpty) r],
        createdById: createdById ?? createdBy?.id,
        createdByName: createdBy?.name,
        createdByUserName: createdBy?.userName,
        isDefault: isDefault,
        isReadonly: isReadonly,
        isActive: isActive,
        createdAt: parseServerDate(createdAt ?? createdAtRaw),
        status: status ?? 'APPROVED',
        rejectionReason: rejectionReason,
      );
}

@freezed
abstract class CommunityCountsDto with _$CommunityCountsDto {
  const factory CommunityCountsDto({
    @Default(0) int members,
    @Default(0) int posts,
  }) = _CommunityCountsDto;

  factory CommunityCountsDto.fromJson(Map<String, dynamic> json) =>
      _$CommunityCountsDtoFromJson(json);
}

@freezed
abstract class CreatorDto with _$CreatorDto {
  const factory CreatorDto({
    String? id,
    String? userName,
    String? displayName,
  }) = _CreatorDto;

  factory CreatorDto.fromJson(Map<String, dynamic> json) => _$CreatorDtoFromJson(json);

  const CreatorDto._();

  String? get name => (displayName?.isNotEmpty ?? false) ? displayName : userName;
}

/// `GET /communities/:id/members` item.
@freezed
abstract class MemberDto with _$MemberDto {
  const factory MemberDto({
    required String id,
    String? joinedAt,
    required MemberUserDto user,
  }) = _MemberDto;

  factory MemberDto.fromJson(Map<String, dynamic> json) => _$MemberDtoFromJson(json);

  const MemberDto._();

  CommunityMember toEntity() => CommunityMember(
        userId: user.id,
        displayName: user.displayName ?? '',
        userName: user.userName ?? '',
        avatar: user.avatar,
        country: user.country,
        joinedAt: parseServerDate(joinedAt),
      );
}

@freezed
abstract class MemberUserDto with _$MemberUserDto {
  const factory MemberUserDto({
    required String id,
    String? userName,
    String? displayName,
    String? avatar,
    String? country,
  }) = _MemberUserDto;

  factory MemberUserDto.fromJson(Map<String, dynamic> json) => _$MemberUserDtoFromJson(json);
}
