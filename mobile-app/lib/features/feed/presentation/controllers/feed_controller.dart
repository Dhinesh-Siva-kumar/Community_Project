import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/feed_repository_impl.dart';
import '../../domain/entities/post.dart';
import '../../domain/repositories/feed_repository.dart';
import 'post_actions.dart';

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

/// Posts from the user's joined communities (Home stream). Like/save are
/// optimistic — see [PostListMutations].
class FeedController extends AsyncNotifier<List<Post>> with PostListMutations {
  static const pageSize = 20;

  @override
  FeedRepository get postRepository => ref.read(feedRepositoryProvider);

  @override
  Future<List<Post>> build() => ref.watch(feedRepositoryProvider).getJoinedFeed(limit: pageSize);

  /// Pull-to-refresh: keeps the current posts on screen until the new ones load.
  Future<void> refresh() async {
    final next = await AsyncValue.guard(() => postRepository.getJoinedFeed(limit: pageSize));
    if (ref.mounted) state = next;
  }

  @override
  List<Post>? get currentPosts => state.value;

  @override
  void replacePost(String postId, Post Function(Post) update) {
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
