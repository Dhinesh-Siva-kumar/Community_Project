import 'package:freezed_annotation/freezed_annotation.dart';

part 'post.freezed.dart';

/// Backend `posts.type` (`GENERAL | HELP | EMERGENCY | ENQUIRY`).
enum PostType {
  general,
  help,
  emergency,
  enquiry;

  static PostType fromApi(String? value) => switch (value?.toUpperCase()) {
        'HELP' => help,
        'EMERGENCY' => emergency,
        'ENQUIRY' => enquiry,
        _ => general,
      };

  String get label => switch (this) {
        general => 'General',
        help => 'Help',
        emergency => 'Emergency',
        enquiry => 'Enquiry',
      };
}

@freezed
abstract class PostAuthor with _$PostAuthor {
  const factory PostAuthor({
    required String id,
    required String userName,
    required String displayName,
    String? avatar,
    @Default(false) bool isTrusted,
  }) = _PostAuthor;

  const PostAuthor._();

  String get name => displayName.isNotEmpty ? displayName : userName;
}

/// A community post in the stream, with the viewer's like/save state.
@freezed
abstract class Post with _$Post {
  const factory Post({
    required String id,
    required String content,
    required PostType type,
    required PostAuthor author,
    required String communityId,
    required String communityName,
    String? communityImage,
    DateTime? createdAt,
    @Default([]) List<String> images,
    String? video,
    @Default(0) int likeCount,
    @Default(0) int commentCount,
    @Default(false) bool isLiked,
    @Default(false) bool isSaved,
  }) = _Post;
}

@freezed
abstract class PostComment with _$PostComment {
  const factory PostComment({
    required String id,
    required String content,
    DateTime? createdAt,
    PostAuthor? author,
  }) = _PostComment;
}
