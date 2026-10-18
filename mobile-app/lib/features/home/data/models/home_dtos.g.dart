// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'home_dtos.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_UserActivityStatsDto _$UserActivityStatsDtoFromJson(
  Map<String, dynamic> json,
) => _UserActivityStatsDto(
  joinedCommunities: (json['joinedCommunities'] as num?)?.toInt() ?? 0,
  userPosts: (json['userPosts'] as num?)?.toInt() ?? 0,
  userBusinesses: (json['userBusinesses'] as num?)?.toInt() ?? 0,
  userEvents: (json['userEvents'] as num?)?.toInt() ?? 0,
  userJobs: (json['userJobs'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$UserActivityStatsDtoToJson(
  _UserActivityStatsDto instance,
) => <String, dynamic>{
  'joinedCommunities': instance.joinedCommunities,
  'userPosts': instance.userPosts,
  'userBusinesses': instance.userBusinesses,
  'userEvents': instance.userEvents,
  'userJobs': instance.userJobs,
};

_JobDto _$JobDtoFromJson(Map<String, dynamic> json) => _JobDto(
  id: json['id'] as String,
  title: json['title'] as String? ?? '',
  companyName: json['companyName'] as String?,
  companyLogo: json['companyLogo'] as String?,
  workMode: json['workMode'] as String?,
  salaryMin: json['salaryMin'] as num?,
  salaryMax: json['salaryMax'] as num?,
  salaryCurrency: json['salaryCurrency'] as String?,
  salaryHidden: json['salaryHidden'] as bool?,
  city: json['city'] as String?,
  country: json['country'] as String?,
  createdAt: json['createdAt'] as String?,
);

Map<String, dynamic> _$JobDtoToJson(_JobDto instance) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'companyName': ?instance.companyName,
  'companyLogo': ?instance.companyLogo,
  'workMode': ?instance.workMode,
  'salaryMin': ?instance.salaryMin,
  'salaryMax': ?instance.salaryMax,
  'salaryCurrency': ?instance.salaryCurrency,
  'salaryHidden': ?instance.salaryHidden,
  'city': ?instance.city,
  'country': ?instance.country,
  'createdAt': ?instance.createdAt,
};

_CommunitySuggestionDto _$CommunitySuggestionDtoFromJson(
  Map<String, dynamic> json,
) => _CommunitySuggestionDto(
  id: json['id'] as String,
  name: json['name'] as String? ?? '',
  image: json['image'] as String?,
  categoryName: json['category_name'] as String?,
  count: json['_count'] == null
      ? null
      : CommunityCountDto.fromJson(json['_count'] as Map<String, dynamic>),
);

Map<String, dynamic> _$CommunitySuggestionDtoToJson(
  _CommunitySuggestionDto instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'image': ?instance.image,
  'category_name': ?instance.categoryName,
  '_count': ?instance.count,
};

_CommunityCountDto _$CommunityCountDtoFromJson(Map<String, dynamic> json) =>
    _CommunityCountDto(
      members: (json['members'] as num?)?.toInt() ?? 0,
      posts: (json['posts'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$CommunityCountDtoToJson(_CommunityCountDto instance) =>
    <String, dynamic>{'members': instance.members, 'posts': instance.posts};

_EventDto _$EventDtoFromJson(Map<String, dynamic> json) => _EventDto(
  id: json['id'] as String,
  title: json['title'] as String? ?? '',
  eventDate: json['eventDate'] as String?,
  eventTime: json['eventTime'] as String?,
  eventCategory: json['eventCategory'] as String?,
  eventMode: json['eventMode'] as String?,
  location: json['location'] as String?,
  address: json['address'] as String?,
  images:
      (json['images'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
);

Map<String, dynamic> _$EventDtoToJson(_EventDto instance) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'eventDate': ?instance.eventDate,
  'eventTime': ?instance.eventTime,
  'eventCategory': ?instance.eventCategory,
  'eventMode': ?instance.eventMode,
  'location': ?instance.location,
  'address': ?instance.address,
  'images': instance.images,
};

_BusinessDto _$BusinessDtoFromJson(Map<String, dynamic> json) => _BusinessDto(
  id: json['id'] as String,
  name: json['name'] as String? ?? '',
  logo: json['logo'] as String?,
  city: json['city'] as String?,
  cityName: json['cityName'] as String?,
  category: json['category'] == null
      ? null
      : BusinessCategoryDto.fromJson(json['category'] as Map<String, dynamic>),
);

Map<String, dynamic> _$BusinessDtoToJson(_BusinessDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'logo': ?instance.logo,
      'city': ?instance.city,
      'cityName': ?instance.cityName,
      'category': ?instance.category,
    };

_BusinessCategoryDto _$BusinessCategoryDtoFromJson(Map<String, dynamic> json) =>
    _BusinessCategoryDto(name: json['name'] as String?);

Map<String, dynamic> _$BusinessCategoryDtoToJson(
  _BusinessCategoryDto instance,
) => <String, dynamic>{'name': ?instance.name};
