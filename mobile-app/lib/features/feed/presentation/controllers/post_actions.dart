import 'dart:math' as math;

import '../../../../core/network/api_exception.dart';
import '../../domain/entities/post.dart';
import '../../domain/repositories/feed_repository.dart';

/// What a `PostCard` can ask of the list that owns its post.
abstract interface class PostActions {
  /// Throws `ApiException` (after rolling back) when the change fails.
  Future<void> toggleLike(String postId);

  /// Throws `ApiException` (after rolling back) when the change fails.
  Future<void> toggleSave(String postId);

  void incrementCommentCount(String postId);
}

/// Optimistic like/save for any controller holding a list of posts: the UI
/// flips immediately and rolls back if the server rejects the change.
mixin PostListMutations implements PostActions {
  final _inFlight = <String>{};

  FeedRepository get postRepository;

  /// The posts currently shown (null while loading).
  List<Post>? get currentPosts;

  /// Replaces the post with [postId] by `update(post)`.
  void replacePost(String postId, Post Function(Post) update);

  @override
  Future<void> toggleLike(String postId) async {
    final before = _find(postId);
    final key = 'like:$postId';
    if (before == null || !_inFlight.add(key)) return;

    final liking = !before.isLiked;
    replacePost(
      postId,
      (p) => p.copyWith(isLiked: liking, likeCount: math.max(0, p.likeCount + (liking ? 1 : -1))),
    );
    try {
      final count = liking ? await postRepository.like(postId) : await postRepository.unlike(postId);
      replacePost(postId, (p) => p.copyWith(likeCount: count));
    } on ApiException catch (e) {
      // 409 "already liked" / 404 "not liked": the server already agrees
      // with the new state (e.g. changed on another device).
      if (e.statusCode == (liking ? 409 : 404)) return;
      replacePost(postId, (p) => p.copyWith(isLiked: before.isLiked, likeCount: before.likeCount));
      rethrow;
    } finally {
      _inFlight.remove(key);
    }
  }

  @override
  Future<void> toggleSave(String postId) async {
    final before = _find(postId);
    final key = 'save:$postId';
    if (before == null || !_inFlight.add(key)) return;

    final saving = !before.isSaved;
    replacePost(postId, (p) => p.copyWith(isSaved: saving));
    try {
      saving ? await postRepository.save(postId) : await postRepository.unsave(postId);
    } on ApiException catch (e) {
      if (e.statusCode == (saving ? 409 : 404)) return;
      replacePost(postId, (p) => p.copyWith(isSaved: before.isSaved));
      rethrow;
    } finally {
      _inFlight.remove(key);
    }
  }

  @override
  void incrementCommentCount(String postId) =>
      replacePost(postId, (p) => p.copyWith(commentCount: p.commentCount + 1));

  Post? _find(String postId) {
    for (final p in currentPosts ?? const <Post>[]) {
      if (p.id == postId) return p;
    }
    return null;
  }
}
