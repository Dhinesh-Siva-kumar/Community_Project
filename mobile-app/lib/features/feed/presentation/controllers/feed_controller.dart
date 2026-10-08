import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../data/repositories/feed_repository_impl.dart';
import '../../domain/entities/post.dart';
import '../../domain/repositories/feed_repository.dart';

/// Stream filter tabs — same as the web dashboard's Community Stream.
enum FeedTab {
  all('All'),
  popular('Popular'),
  help('Help'),
  emergency('Emergency'),
  enquiry('Enquiry');

  const FeedTab(this.label);
  final String label;
}

/// Filters/sorts the fetched posts for [tab]. Popular = likes + comments,
/// ties broken by newest; every other tab is newest first.
List<Post> applyFeedTab(List<Post> posts, FeedTab tab) {
  int newest(Post a, Post b) {
    final at = a.createdAt, bt = b.createdAt;
    if (at == null || bt == null) return (bt == null ? 0 : 1) - (at == null ? 0 : 1);
    return bt.compareTo(at);
  }

  final type = switch (tab) {
    FeedTab.help => PostType.help,
    FeedTab.emergency => PostType.emergency,
    FeedTab.enquiry => PostType.enquiry,
    FeedTab.all || FeedTab.popular => null,
  };
  final result = [
    for (final p in posts)
      if (type == null || p.type == type) p,
  ];
  if (tab == FeedTab.popular) {
    result.sort((a, b) {
      final byScore = (b.likeCount + b.commentCount).compareTo(a.likeCount + a.commentCount);
      return byScore != 0 ? byScore : newest(a, b);
    });
  } else {
    result.sort(newest);
  }
  return result;
}

class FeedTabController extends Notifier<FeedTab> {
  @override
  FeedTab build() => FeedTab.all;

  void select(FeedTab tab) => state = tab;
}

final feedTabProvider = NotifierProvider<FeedTabController, FeedTab>(FeedTabController.new);

/// Posts from the user's joined communities. Like/save are optimistic: the
/// UI flips immediately and rolls back if the server rejects the change.
class FeedController extends AsyncNotifier<List<Post>> {
  static const pageSize = 20;

  final _inFlight = <String>{};

  FeedRepository get _repo => ref.read(feedRepositoryProvider);

  @override
  Future<List<Post>> build() => ref.watch(feedRepositoryProvider).getJoinedFeed(limit: pageSize);

  /// Pull-to-refresh: keeps the current posts on screen until the new ones load.
  Future<void> refresh() async {
    final next = await AsyncValue.guard(() => _repo.getJoinedFeed(limit: pageSize));
    if (ref.mounted) state = next;
  }

  /// Throws [ApiException] (after rolling back) when the change fails.
  Future<void> toggleLike(String postId) async {
    final before = _find(postId);
    final key = 'like:$postId';
    if (before == null || !_inFlight.add(key)) return;

    final liking = !before.isLiked;
    _replace(
      postId,
      (p) => p.copyWith(
        isLiked: liking,
        likeCount: math.max(0, p.likeCount + (liking ? 1 : -1)),
      ),
    );
    try {
      final count = liking ? await _repo.like(postId) : await _repo.unlike(postId);
      _replace(postId, (p) => p.copyWith(likeCount: count));
    } on ApiException catch (e) {
      // 409 "already liked" / 404 "not liked": the server already agrees
      // with the new state (e.g. changed on another device).
      if (e.statusCode == (liking ? 409 : 404)) return;
      _replace(postId, (p) => p.copyWith(isLiked: before.isLiked, likeCount: before.likeCount));
      rethrow;
    } finally {
      _inFlight.remove(key);
    }
  }

  /// Throws [ApiException] (after rolling back) when the change fails.
  Future<void> toggleSave(String postId) async {
    final before = _find(postId);
    final key = 'save:$postId';
    if (before == null || !_inFlight.add(key)) return;

    final saving = !before.isSaved;
    _replace(postId, (p) => p.copyWith(isSaved: saving));
    try {
      saving ? await _repo.save(postId) : await _repo.unsave(postId);
    } on ApiException catch (e) {
      if (e.statusCode == (saving ? 409 : 404)) return;
      _replace(postId, (p) => p.copyWith(isSaved: before.isSaved));
      rethrow;
    } finally {
      _inFlight.remove(key);
    }
  }

  void incrementCommentCount(String postId) =>
      _replace(postId, (p) => p.copyWith(commentCount: p.commentCount + 1));

  Post? _find(String postId) {
    for (final p in state.value ?? const <Post>[]) {
      if (p.id == postId) return p;
    }
    return null;
  }

  void _replace(String postId, Post Function(Post) update) {
    final posts = state.value;
    if (posts == null || !ref.mounted) return;
    state = AsyncData([
      for (final p in posts) p.id == postId ? update(p) : p,
    ]);
  }
}

/// Auto-disposed so a signed-out session's posts never outlive its screens.
final feedControllerProvider =
    AsyncNotifierProvider.autoDispose<FeedController, List<Post>>(FeedController.new);

/// The feed as shown for the selected tab.
final visiblePostsProvider = Provider<AsyncValue<List<Post>>>((ref) {
  final tab = ref.watch(feedTabProvider);
  return ref.watch(feedControllerProvider).whenData((posts) => applyFeedTab(posts, tab));
});
