import '../entities/post.dart';

/// Community stream: posts from the communities the user has joined.
/// Every method throws `ApiException`.
abstract interface class FeedRepository {
  Future<List<Post>> getJoinedFeed({int limit = 20});

  /// Returns the post's like count after the change.
  Future<int> like(String postId);
  Future<int> unlike(String postId);

  Future<void> save(String postId);
  Future<void> unsave(String postId);

  /// Newest first.
  Future<List<PostComment>> getComments(String postId, {int page = 1, int limit = 20});
  Future<PostComment> addComment(String postId, String content);
}
