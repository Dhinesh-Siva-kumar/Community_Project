import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/utils/date_utils.dart';
import '../../domain/entities/post.dart';

part 'post_dtos.freezed.dart';
part 'post_dtos.g.dart';

/// `formatPost()` in backend posts.service.ts.
@freezed
abstract class PostDto with _$PostDto {
  const factory PostDto({
    required String id,
    @Default('') String content,
    String? type,
    String? status,
    String? rejectionReason,
    required String communityId,
    String? createdAt,
    @Default([]) List<String> images,
    String? video,
    required PostUserDto user,
    PostCommunityDto? community,
    @JsonKey(name: '_count') @Default(PostCountDto()) PostCountDto count,
    @Default(false) bool isLiked,
    @Default(false) bool isSaved,
  }) = _PostDto;

  factory PostDto.fromJson(Map<String, dynamic> json) => _$PostDtoFromJson(json);

  const PostDto._();

  Post toEntity() => Post(
        id: id,
        content: content,
        type: PostType.fromApi(type),
        author: user.toEntity(),
        communityId: communityId,
        communityName: community?.name ?? 'Community',
        communityImage: community?.image,
        createdAt: parseServerDate(createdAt),
        images: images,
        video: video,
        likeCount: count.likes,
        commentCount: count.comments,
        isLiked: isLiked,
        isSaved: isSaved,
        status: PostStatus.fromApi(status),
        rejectionReason: rejectionReason,
      );
}

@freezed
abstract class PostUserDto with _$PostUserDto {
  const factory PostUserDto({
    required String id,
    @Default('') String userName,
    @Default('') String displayName,
    String? avatar,
    @Default(false) bool isTrusted,
  }) = _PostUserDto;

  factory PostUserDto.fromJson(Map<String, dynamic> json) => _$PostUserDtoFromJson(json);

  const PostUserDto._();

  PostAuthor toEntity() => PostAuthor(
        id: id,
        userName: userName,
        displayName: displayName,
        avatar: avatar,
        isTrusted: isTrusted,
      );
}

@freezed
abstract class PostCommunityDto with _$PostCommunityDto {
  const factory PostCommunityDto({
    String? id,
    String? name,
    String? image,
  }) = _PostCommunityDto;

  factory PostCommunityDto.fromJson(Map<String, dynamic> json) =>
      _$PostCommunityDtoFromJson(json);
}

@freezed
abstract class PostCountDto with _$PostCountDto {
  const factory PostCountDto({
    @Default(0) int comments,
    @Default(0) int likes,
  }) = _PostCountDto;

  factory PostCountDto.fromJson(Map<String, dynamic> json) => _$PostCountDtoFromJson(json);
}

/// `GET /posts/:id/comments` item and `POST /posts/:id/comments` response.
@freezed
abstract class CommentDto with _$CommentDto {
  const factory CommentDto({
    required String id,
    @Default('') String content,
    String? createdAt,
    PostUserDto? user,
  }) = _CommentDto;

  factory CommentDto.fromJson(Map<String, dynamic> json) => _$CommentDtoFromJson(json);

  const CommentDto._();

  PostComment toEntity() => PostComment(
        id: id,
        content: content,
        createdAt: parseServerDate(createdAt),
        author: user?.toEntity(),
      );
}
