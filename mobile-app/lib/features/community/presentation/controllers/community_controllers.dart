import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/json_utils.dart';
import '../../../../core/widgets/paged_list.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../feed/data/repositories/feed_repository_impl.dart';
import '../../../feed/domain/entities/post.dart';
import '../../../feed/domain/repositories/feed_repository.dart';
import '../../../feed/presentation/controllers/feed_controller.dart';
import '../../../feed/presentation/controllers/post_actions.dart';
import '../../../home/presentation/controllers/home_providers.dart';
import '../../data/community_socket.dart';
import '../../data/repositories/community_repository_impl.dart';
import '../../domain/entities/community.dart';
import '../../domain/repositories/community_repository.dart';

// ── Community list ──────────────────────────────────────────────────────────

enum CommunityScope {
  all('All'),
  joined('Joined'),
  trending('Trending'),
  mine('Mine');

  const CommunityScope(this.label);
  final String label;
}

/// What the Community tab is showing: all, joined, trending or created-by-me
/// communities, optionally filtered by a search term (all / joined only).
typedef CommunityQuery = ({CommunityScope scope, String search, Map<String, String> filters});

class CommunityQueryController extends Notifier<CommunityQuery> {
  @override
  CommunityQuery build() => (scope: CommunityScope.all, search: '', filters: const {});

  void setScope(CommunityScope value) => state = (scope: value, search: state.search, filters: state.filters);

  void setSearch(String value) => state = (scope: state.scope, search: value.trim(), filters: state.filters);

  /// Sets (or with null removes) one filter.
  void setFilter(String key, String? value) {
    final next = Map.of(state.filters);
    value == null ? next.remove(key) : next[key] = value;
    state = (scope: state.scope, search: state.search, filters: next);
  }

  void clearFilters() => state = (scope: state.scope, search: state.search, filters: const {});
}

final communityQueryProvider =
    NotifierProvider<CommunityQueryController, CommunityQuery>(CommunityQueryController.new);

class CommunityListController extends PagedController<Community> {
  late CommunityQuery _query;

  @override
  Future<Paged<Community>> build() {
    _query = ref.watch(communityQueryProvider);
    return fetchPage(1);
  }

  @override
  Future<Paged<Community>> fetchPage(int page) {
    final repo = ref.read(communityRepositoryProvider);
    return _query.scope == CommunityScope.mine
        ? repo.myCommunities(page: page)
        : repo.list(
            page: page,
            search: _query.search,
            joinedOnly: _query.scope == CommunityScope.joined,
            // Web's "Trending" tab: communities ranked by member count.
            filters: _query.scope == CommunityScope.trending
                ? {..._query.filters, 'sortBy': 'members'}
                : _query.filters,
          );
  }

  /// Deletes one of the user's communities. Throws `ApiException`.
  Future<void> delete(String id) async {
    await ref.read(communityRepositoryProvider).deleteCommunity(id);
    updateItems((items) => [for (final c in items) if (c.id != id) c]);
  }

  /// Join / Leave straight from a list card. Throws `ApiException`.
  Future<void> setJoined(Community community, bool join) async {
    final updated = await setMembership(ref, community, join: join);
    // Leaving drops the card from the "Joined" tab; anywhere else it just flips.
    final dropped = !join && _query.scope == CommunityScope.joined;
    updateItems(
      (items) => [
        for (final c in items)
          if (c.id != updated.id)
            c
          else if (!dropped)
            updated,
      ],
      totalDelta: dropped ? -1 : 0,
    );
  }
}

final communityListProvider = AsyncNotifierProvider.autoDispose<CommunityListController,
    Paged<Community>>(CommunityListController.new);

// ── Membership ──────────────────────────────────────────────────────────────

/// Joins or leaves [community] and refreshes Home's counters/stream. Returns
/// the updated community; the caller applies it to its own state (a notifier
/// must not look itself up through its own `Ref`). Throws `ApiException`.
Future<Community> setMembership(Ref ref, Community community, {required bool join}) async {
  final repo = ref.read(communityRepositoryProvider);
  join ? await repo.join(community.id) : await repo.leave(community.id);

  final updated = community.copyWith(
    isJoined: join,
    memberCount: math.max(0, community.memberCount + (join ? 1 : -1)),
  );
  ref
    ..invalidate(userActivityStatsProvider)
    ..invalidate(suggestedCommunitiesProvider)
    ..invalidate(feedControllerProvider);
  return updated;
}

// ── Community detail ────────────────────────────────────────────────────────

class CommunityDetailController extends AsyncNotifier<Community> {
  CommunityDetailController(this.communityId);

  final String communityId;

  @override
  Future<Community> build() => ref.watch(communityRepositoryProvider).getCommunity(communityId);

  /// Throws `ApiException`.
  Future<void> setJoined(bool join) async {
    final current = state.value;
    if (current == null) return;
    final updated = await setMembership(ref, current, join: join);
    // Keep an open Community list in step with the detail page.
    if (ref.exists(communityListProvider)) {
      final dropped = !join && ref.read(communityQueryProvider).scope == CommunityScope.joined;
      ref.read(communityListProvider.notifier).updateItems(
            (items) => [
              for (final c in items)
                if (c.id != updated.id)
                  c
                else if (!dropped)
                  updated,
            ],
            totalDelta: dropped ? -1 : 0,
          );
    }
    if (ref.mounted) state = AsyncData(updated);
  }
}

final communityDetailProvider = AsyncNotifierProvider.autoDispose
    .family<CommunityDetailController, Community, String>(CommunityDetailController.new);

// ── Community posts / my posts / members ────────────────────────────────────

/// Paged posts with optimistic like/save (shared by the two post tabs).
abstract class _PagedPostsController extends PagedController<Post> with PostListMutations {
  @override
  FeedRepository get postRepository => ref.read(feedRepositoryProvider);

  CommunityRepository get communities => ref.read(communityRepositoryProvider);

  @override
  List<Post>? get currentPosts => state.value?.items;

  @override
  void replacePost(String postId, Post Function(Post) update) =>
      updateItems((items) => [for (final p in items) p.id == postId ? update(p) : p]);
}

class CommunityPostsController extends _PagedPostsController {
  CommunityPostsController(this.communityId);

  final String communityId;

  /// Joins the community's live room while this list is alive (see `CommunitySocket`).
  @override
  Future<Paged<Post>> build() {
    final socket = ref.read(communitySocketProvider);
    final myId = ref.read(currentUserProvider)?.id;
    socket.joinCommunity(communityId);

    final subs = <StreamSubscription<Object?>>[
      socket.postCreated.listen((p) {
        if (p.communityId != communityId) return;
        updateItems((items) => items.any((x) => x.id == p.id) ? items : [p, ...items]);
      }),
      socket.postUpdated.listen((p) {
        // The broadcast is viewer-neutral: keep this user's own like/save state.
        replacePost(p.id, (old) => p.copyWith(isLiked: old.isLiked, isSaved: old.isSaved));
      }),
      socket.postRemoved.listen((id) => updateItems((items) => [for (final p in items) if (p.id != id) p])),
      socket.postLikes.listen((e) {
        // The actor's own toggleLike is already optimistic; don't fight it.
        if (e.actorId == myId) return;
        replacePost(e.postId, (p) => p.copyWith(likeCount: e.likeCount));
      }),
      socket.postComments.listen((e) {
        if (e.actorId == myId) return; // the comment box already bumped it
        replacePost(e.postId, (p) => p.copyWith(commentCount: e.commentCount));
      }),
      // Anything missed while offline.
      socket.reconnections.listen((_) => unawaited(refresh())),
    ];
    ref.onDispose(() {
      for (final s in subs) {
        unawaited(s.cancel());
      }
      socket.leaveCommunity(communityId);
    });
    return fetchPage(1);
  }

  @override
  Future<Paged<Post>> fetchPage(int page) => communities.communityPosts(communityId, page: page);
}

final communityPostsProvider = AsyncNotifierProvider.autoDispose
    .family<CommunityPostsController, Paged<Post>, String>(CommunityPostsController.new);

class MyPostsController extends _PagedPostsController {
  MyPostsController(this.communityId);

  final String communityId;

  @override
  Future<Paged<Post>> fetchPage(int page) => communities.myPosts(communityId, page: page);

  /// Deletes one of the user's posts. Throws `ApiException`.
  Future<void> delete(String postId) async {
    await postRepository.deletePost(postId);
    updateItems((items) => [for (final p in items) if (p.id != postId) p]);
  }
}

final myPostsProvider = AsyncNotifierProvider.autoDispose
    .family<MyPostsController, Paged<Post>, String>(MyPostsController.new);

/// The user's posts across every community; family arg = status filter
/// (empty = all statuses).
class AllMyPostsController extends _PagedPostsController {
  AllMyPostsController(this.status);

  final String status;

  @override
  Future<Paged<Post>> fetchPage(int page) =>
      communities.myPosts(null, page: page, status: status.isEmpty ? null : status);

  /// Throws `ApiException`.
  Future<void> delete(String postId) async {
    await postRepository.deletePost(postId);
    updateItems((items) => [for (final p in items) if (p.id != postId) p]);
  }
}

final allMyPostsProvider = AsyncNotifierProvider.autoDispose
    .family<AllMyPostsController, Paged<Post>, String>(AllMyPostsController.new);

class CommunityMembersController extends PagedController<CommunityMember> {
  CommunityMembersController(this.communityId);

  final String communityId;

  @override
  Future<Paged<CommunityMember>> fetchPage(int page) =>
      ref.read(communityRepositoryProvider).members(communityId, page: page);
}

final communityMembersProvider = AsyncNotifierProvider.autoDispose
    .family<CommunityMembersController, Paged<CommunityMember>, String>(
        CommunityMembersController.new);
