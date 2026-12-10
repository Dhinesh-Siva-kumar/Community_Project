import '../entities/post.dart';

/// Community stream: posts from the communities the user has joined.
/// Every method throws `ApiException`.
abstract interface class FeedRepository {
  Future<List<Post>> getJoinedFeed({int limit = 20});

  /// One member's approved posts, newest first (public profile Posts/Media tabs).
  Future<List<Post>> getMemberPosts(String userId, {bool mediaOnly = false, int page = 1, int limit = 18});

  /// One post (approved, or any status when it's the caller's own).
  Future<Post> getPost(String postId);

  /// Deletes the caller's own post.
  Future<void> deletePost(String postId);

  /// Returns the post's like count after the change.
  Future<int> like(String postId);
  Future<int> unlike(String postId);

  Future<void> save(String postId);
  Future<void> unsave(String postId);

  /// Newest first.
  Future<List<PostComment>> getComments(String postId, {int page = 1, int limit = 20});
  Future<PostComment> addComment(String postId, String content);

  /// Flags a post for admin review (`POST /reports`).
  Future<void> reportPost(String postId, String? reason);

  /// Comment author or admin only.
  Future<void> deleteComment(String commentId);
}
