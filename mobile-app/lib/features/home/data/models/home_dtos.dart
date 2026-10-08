import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/utils/date_utils.dart';
import '../../domain/entities/home_entities.dart';

part 'home_dtos.freezed.dart';
part 'home_dtos.g.dart';

/// `GET /users/dashboard` for a non-admin user.
@freezed
abstract class UserActivityStatsDto with _$UserActivityStatsDto {
  const factory UserActivityStatsDto({
    @Default(0) int joinedCommunities,
    @Default(0) int userPosts,
    @Default(0) int userBusinesses,
    @Default(0) int userEvents,
    @Default(0) int userJobs,
  }) = _UserActivityStatsDto;

  factory UserActivityStatsDto.fromJson(Map<String, dynamic> json) =>
      _$UserActivityStatsDtoFromJson(json);

  const UserActivityStatsDto._();

  UserActivityStats toEntity() => UserActivityStats(
        joinedCommunities: joinedCommunities,
        userPosts: userPosts,
        userBusinesses: userBusinesses,
        userEvents: userEvents,
        userJobs: userJobs,
      );
}

/// `shapeJob()` in backend jobs.service.ts (only the fields Home shows).
@freezed
abstract class JobDto with _$JobDto {
  const factory JobDto({
    required String id,
    @Default('') String title,
    String? companyName,
    String? companyLogo,
    String? workMode,
    num? salaryMin,
    num? salaryMax,
    String? salaryCurrency,
    bool? salaryHidden,
    String? city,
    String? country,
    String? createdAt,
  }) = _JobDto;

  factory JobDto.fromJson(Map<String, dynamic> json) => _$JobDtoFromJson(json);

  const JobDto._();

  JobSummary toEntity() => JobSummary(
        id: id,
        title: title,
        companyName: companyName,
        companyLogo: companyLogo,
        workMode: workMode,
        salaryMin: salaryMin?.toInt(),
        salaryMax: salaryMax?.toInt(),
        salaryCurrency: salaryCurrency,
        salaryHidden: salaryHidden ?? false,
        city: city,
        country: country,
        createdAt: parseServerDate(createdAt),
      );
}

/// `GET /communities/suggested` item — raw snake_case community row.
@freezed
abstract class CommunitySuggestionDto with _$CommunitySuggestionDto {
  const factory CommunitySuggestionDto({
    required String id,
    @Default('') String name,
    String? image,
    @JsonKey(name: 'category_name') String? categoryName,
    @JsonKey(name: '_count') CommunityCountDto? count,
  }) = _CommunitySuggestionDto;

  factory CommunitySuggestionDto.fromJson(Map<String, dynamic> json) =>
      _$CommunitySuggestionDtoFromJson(json);

  const CommunitySuggestionDto._();

  CommunitySuggestion toEntity() => CommunitySuggestion(
        id: id,
        name: name,
        image: image,
        categoryName: categoryName,
        memberCount: count?.members ?? 0,
      );
}

@freezed
abstract class CommunityCountDto with _$CommunityCountDto {
  const factory CommunityCountDto({
    @Default(0) int members,
    @Default(0) int posts,
  }) = _CommunityCountDto;

  factory CommunityCountDto.fromJson(Map<String, dynamic> json) =>
      _$CommunityCountDtoFromJson(json);
}

/// `GET /events` item (events.service.ts `findAll`).
@freezed
abstract class EventDto with _$EventDto {
  const factory EventDto({
    required String id,
    @Default('') String title,
    String? eventDate,
    String? eventTime,
    String? eventCategory,
    String? eventMode,
    String? location,
    String? address,
    @Default([]) List<String> images,
  }) = _EventDto;

  factory EventDto.fromJson(Map<String, dynamic> json) => _$EventDtoFromJson(json);

  const EventDto._();

  EventSummary toEntity() => EventSummary(
        id: id,
        title: title,
        eventDate: parseServerDate(eventDate),
        eventTime: eventTime,
        category: eventCategory,
        mode: eventMode,
        location: location,
        address: address,
        image: images.isEmpty ? null : images.first,
      );
}

/// `GET /business` item: the raw row plus `category: { id, name, icon }`.
@freezed
abstract class BusinessDto with _$BusinessDto {
  const factory BusinessDto({
    required String id,
    @Default('') String name,
    String? logo,
    String? city,
    String? cityName,
    BusinessCategoryDto? category,
  }) = _BusinessDto;

  factory BusinessDto.fromJson(Map<String, dynamic> json) => _$BusinessDtoFromJson(json);

  const BusinessDto._();

  BusinessSummary toEntity() => BusinessSummary(
        id: id,
        name: name,
        logo: logo,
        categoryName: category?.name,
        city: cityName ?? city,
      );
}

@freezed
abstract class BusinessCategoryDto with _$BusinessCategoryDto {
  const factory BusinessCategoryDto({String? name}) = _BusinessCategoryDto;

  factory BusinessCategoryDto.fromJson(Map<String, dynamic> json) =>
      _$BusinessCategoryDtoFromJson(json);
}
