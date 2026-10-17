// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'post_dtos.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_PostDto _$PostDtoFromJson(Map<String, dynamic> json) => _PostDto(
  id: json['id'] as String,
  content: json['content'] as String? ?? '',
  type: json['type'] as String?,
  status: json['status'] as String?,
  rejectionReason: json['rejectionReason'] as String?,
  communityId: json['communityId'] as String,
  createdAt: json['createdAt'] as String?,
  images:
      (json['images'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
  video: json['video'] as String?,
  user: PostUserDto.fromJson(json['user'] as Map<String, dynamic>),
  community: json['community'] == null
      ? null
      : PostCommunityDto.fromJson(json['community'] as Map<String, dynamic>),
  count: json['_count'] == null
      ? const PostCountDto()
      : PostCountDto.fromJson(json['_count'] as Map<String, dynamic>),
  isLiked: json['isLiked'] as bool? ?? false,
  isSaved: json['isSaved'] as bool? ?? false,
);

Map<String, dynamic> _$PostDtoToJson(_PostDto instance) => <String, dynamic>{
  'id': instance.id,
  'content': instance.content,
  'type': ?instance.type,
  'status': ?instance.status,
  'rejectionReason': ?instance.rejectionReason,
  'communityId': instance.communityId,
  'createdAt': ?instance.createdAt,
  'images': instance.images,
  'video': ?instance.video,
  'user': instance.user,
  'community': ?instance.community,
  '_count': instance.count,
  'isLiked': instance.isLiked,
  'isSaved': instance.isSaved,
};

_PostUserDto _$PostUserDtoFromJson(Map<String, dynamic> json) => _PostUserDto(
  id: json['id'] as String,
  userName: json['userName'] as String? ?? '',
  displayName: json['displayName'] as String? ?? '',
  avatar: json['avatar'] as String?,
  isTrusted: json['isTrusted'] as bool? ?? false,
);

Map<String, dynamic> _$PostUserDtoToJson(_PostUserDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'userName': instance.userName,
      'displayName': instance.displayName,
      'avatar': ?instance.avatar,
      'isTrusted': instance.isTrusted,
    };

_PostCommunityDto _$PostCommunityDtoFromJson(Map<String, dynamic> json) =>
    _PostCommunityDto(
      id: json['id'] as String?,
      name: json['name'] as String?,
      image: json['image'] as String?,
    );

Map<String, dynamic> _$PostCommunityDtoToJson(_PostCommunityDto instance) =>
    <String, dynamic>{
      'id': ?instance.id,
      'name': ?instance.name,
      'image': ?instance.image,
    };

_PostCountDto _$PostCountDtoFromJson(Map<String, dynamic> json) =>
    _PostCountDto(
      comments: (json['comments'] as num?)?.toInt() ?? 0,
      likes: (json['likes'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$PostCountDtoToJson(_PostCountDto instance) =>
    <String, dynamic>{'comments': instance.comments, 'likes': instance.likes};

_CommentDto _$CommentDtoFromJson(Map<String, dynamic> json) => _CommentDto(
  id: json['id'] as String,
  content: json['content'] as String? ?? '',
  createdAt: json['createdAt'] as String?,
  user: json['user'] == null
      ? null
      : PostUserDto.fromJson(json['user'] as Map<String, dynamic>),
);

Map<String, dynamic> _$CommentDtoToJson(_CommentDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'content': instance.content,
      'createdAt': ?instance.createdAt,
      'user': ?instance.user,
    };
