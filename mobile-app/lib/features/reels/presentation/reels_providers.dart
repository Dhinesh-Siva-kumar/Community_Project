import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../follows/data/follow_repository.dart';
import '../data/reels_repository.dart';
import '../domain/reel.dart';

/// Server switch + limits. Cached for the session; the Reels tab shows an
/// "unavailable" state when the server has Reels turned off.
final reelConfigProvider = FutureProvider<ReelConfig>((ref) => ref.watch(reelsRepositoryProvider).config());

/// One mute switch for every player, like the web feed (remembered while the app runs).
class ReelMuteController extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

final reelMutedProvider = NotifierProvider<ReelMuteController, bool>(ReelMuteController.new);

/// The selected feed tab.
class ReelTabController extends Notifier<ReelFeedTab> {
  @override
  ReelFeedTab build() => ReelFeedTab.forYou;

  void select(ReelFeedTab tab) => state = tab;
}

final reelTabProvider = NotifierProvider<ReelTabController, ReelFeedTab>(ReelTabController.new);

// ── Background upload (Instagram-style) ─────────────────────────────────────

enum ReelUploadStatus { uploading, processing, done, error }

/// State of the one background upload a member can have in flight at a time.
class ReelUploadState {
  const ReelUploadState({required this.status, this.progress = 0, this.reel, this.error});

  final ReelUploadStatus status;
  final double progress;
  final Reel? reel;
  final String? error;
}

/// `ReelCreateScreen` hands the upload off here instead of awaiting it
/// locally, so it keeps running (and this state keeps updating) after the
/// member is redirected away to the Reels feed. There is only ever one at a
/// time — starting a new one replaces whatever was there.
class ReelUploadController extends Notifier<ReelUploadState?> {
  ReelSource? _source;
  ReelEdit? _edit;
  ReelDetails? _details;
  Timer? _poll;

  @override
  ReelUploadState? build() {
    // This provider deliberately isn't autoDispose (it must outlive the
    // create screen), so — unlike every other reels provider — it is never
    // incidentally cleared by widget unmount on logout. Without this, User
    // 1's upload banner would leak into User 2's session on the same device.
    ref.listen(authControllerProvider, (previous, next) {
      _poll?.cancel();
      _source = null;
      _edit = null;
      _details = null;
      state = null;
    });
    return null;
  }

  Future<void> start(ReelSource source, ReelEdit edit, ReelDetails details) async {
    _poll?.cancel();
    _source = source;
    _edit = edit;
    _details = details;
    state = const ReelUploadState(status: ReelUploadStatus.uploading);
    try {
      final reel = await ref.read(reelsRepositoryProvider).upload(
            source,
            edit,
            details,
            onProgress: (sent, total) {
              if (total > 0) state = ReelUploadState(status: ReelUploadStatus.uploading, progress: sent / total);
            },
          );
      _land(reel);
    } on ApiException catch (e) {
      state = ReelUploadState(status: ReelUploadStatus.error, error: _uploadMessage(e));
    }
  }

  String _uploadMessage(ApiException e) => switch (e.code) {
        'REEL_DAILY_LIMIT' => tr("You've reached today's upload limit. Try again tomorrow."),
        'REELS_PUBLISHING_DISABLED' || 'REELS_PROCESSING_UNAVAILABLE' => tr("Uploading reels isn't available right now."),
        'UPLOAD_LIMIT_FILE_SIZE' => tr('This video is too large.'),
        'UPLOAD_INVALID_TYPE' => tr('Choose an MP4, MOV or WebM video.'),
        // reelUploadLimiter (10 uploads / 10 min) answers 429 with a plain
        // message and no `code` — its raw message is already accurate.
        _ => e.statusCode == 413 ? tr('This video is too large.') : e.message,
      };

  void _land(Reel reel) {
    state = ReelUploadState(
      status: reel.status == ReelStatus.processing ? ReelUploadStatus.processing : ReelUploadStatus.done,
      progress: 1,
      reel: reel,
    );
    ref.invalidate(myReelsProvider(MyReelsList.mine));
    if (reel.status == ReelStatus.processing) _startPolling(reel.id);
  }

  /// Checks every 3s until the server has finished (or given up on) the video.
  void _startPolling(String reelId) {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) async {
      try {
        final reel = await ref.read(reelsRepositoryProvider).reel(reelId);
        if (state?.reel?.id != reelId) return;
        state = ReelUploadState(
          status: reel.status == ReelStatus.processing ? ReelUploadStatus.processing : ReelUploadStatus.done,
          progress: 1,
          reel: reel,
        );
        if (reel.status != ReelStatus.processing) {
          _poll?.cancel();
          ref.invalidate(myReelsProvider(MyReelsList.mine));
        }
      } on ApiException {
        // A dropped poll is retried on the next tick.
      }
    });
  }

  /// Re-runs the same upload with whatever was last sent.
  Future<void> retry() async {
    if (_source == null || _edit == null || _details == null) return;
    await start(_source!, _edit!, _details!);
  }

  void dismiss() {
    _poll?.cancel();
    state = null;
  }
}

final reelUploadProvider = NotifierProvider<ReelUploadController, ReelUploadState?>(ReelUploadController.new);

/// A growing list of reels loaded page by page (feed tabs, search, profile).
class ReelListState {
  const ReelListState({this.items = const [], this.next, this.loadingMore = false, this.loadMoreError});

  final List<Reel> items;
  final String? next;
  final bool loadingMore;
  final String? loadMoreError;

  bool get hasMore => next != null;

  ReelListState copyWith({List<Reel>? items, String? Function()? next, bool? loadingMore, String? Function()? loadMoreError}) =>
      ReelListState(
        items: items ?? this.items,
        next: next == null ? this.next : next(),
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: loadMoreError == null ? this.loadMoreError : loadMoreError(),
      );
}

/// Shared paging + optimistic like/save for any list of reels.
abstract class ReelListController extends AsyncNotifier<ReelListState> {
  ReelsRepository get repo => ref.read(reelsRepositoryProvider);

  /// Loads one page; [cursor] is null for the first.
  Future<ReelSlice<Reel>> fetch(String? cursor);

  final _inFlight = <String>{};

  @override
  Future<ReelListState> build() async {
    final page = await fetch(null);
    return ReelListState(items: page.items, next: page.next);
  }

  Future<void> refresh() async {
    final next = await AsyncValue.guard(() async {
      final page = await fetch(null);
      return ReelListState(items: page.items, next: page.next);
    });
    if (ref.mounted) state = next;
  }

  /// Appends the next page; errors stay on the list so the UI can offer a retry.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(current.copyWith(loadingMore: true, loadMoreError: () => null));
    try {
      final page = await fetch(current.next);
      if (!ref.mounted) return;
      final seen = {for (final r in current.items) r.id};
      state = AsyncData(current.copyWith(
        items: [...current.items, ...page.items.where((r) => seen.add(r.id))],
        next: () => page.next,
        loadingMore: false,
      ));
    } on ApiException catch (e) {
      if (ref.mounted) state = AsyncData(current.copyWith(loadingMore: false, loadMoreError: () => e.message));
    }
  }

  void replace(String id, Reel Function(Reel) update) {
    final current = state.value;
    if (current == null || !ref.mounted) return;
    state = AsyncData(current.copyWith(items: [for (final r in current.items) r.id == id ? update(r) : r]));
  }

  /// Follow/unfollow affects every reel by that creator in THIS list, not just the one in view
  /// (other feed/viewer lists are separate controller instances and won't reflect it until reloaded).
  void replaceByAuthor(String authorId, ReelUser Function(ReelUser) update) {
    final current = state.value;
    if (current == null || !ref.mounted) return;
    state = AsyncData(current.copyWith(
      items: [for (final r in current.items) r.user.id == authorId ? r.copyWith(user: update(r.user)) : r],
    ));
  }

  /// NONE -> follow (or request); PENDING -> cancel the request. Hidden once
  /// ACCEPTED in the UI, so this never has to unfollow an accepted follow from here.
  Future<void> toggleFollow(String authorId, String currentStatus) async {
    if (currentStatus == 'ACCEPTED' || !_inFlight.add('follow:$authorId')) return;
    final requesting = currentStatus == 'NONE';
    final follows = ref.read(followRepositoryProvider);
    try {
      final result = requesting ? await follows.follow(authorId) : await follows.unfollow(authorId);
      if (ref.mounted) replaceByAuthor(authorId, (u) => u.copyWith(followStatus: result.followStatus));
    } finally {
      _inFlight.remove('follow:$authorId');
    }
  }

  void remove(String id) {
    final current = state.value;
    if (current == null || !ref.mounted) return;
    state = AsyncData(current.copyWith(items: [for (final r in current.items) if (r.id != id) r]));
  }

  Reel? find(String id) => state.value?.items.where((r) => r.id == id).firstOrNull;

  /// Flips like at once and rolls back if the server refuses. Throws `ApiException`.
  Future<void> toggleLike(String id) async {
    final before = find(id);
    if (before == null || !_inFlight.add('like:$id')) return;
    final liking = !before.isLiked;
    replace(id, (r) => r.copyWith(isLiked: liking, likes: math.max(0, r.likes + (liking ? 1 : -1))));
    try {
      final count = liking ? await repo.like(id) : await repo.unlike(id);
      replace(id, (r) => r.copyWith(likes: count));
    } on ApiException catch (e) {
      // 409 "already liked" / 404 "not liked": the server already agrees.
      if (e.statusCode == (liking ? 409 : 404)) return;
      replace(id, (r) => r.copyWith(isLiked: before.isLiked, likes: before.likes));
      rethrow;
    } finally {
      _inFlight.remove('like:$id');
    }
  }

  /// Throws `ApiException` after rolling back.
  Future<void> toggleSave(String id) async {
    final before = find(id);
    if (before == null || !_inFlight.add('save:$id')) return;
    final saving = !before.isSaved;
    replace(id, (r) => r.copyWith(isSaved: saving));
    try {
      saving ? await repo.save(id) : await repo.unsave(id);
    } on ApiException catch (e) {
      if (e.statusCode == (saving ? 409 : 404)) return;
      replace(id, (r) => r.copyWith(isSaved: before.isSaved));
      rethrow;
    } finally {
      _inFlight.remove('save:$id');
    }
  }
}

/// One feed tab (`For you`, `Trending`, `Latest`).
class ReelFeedController extends ReelListController {
  ReelFeedController(this.tab);

  final ReelFeedTab tab;

  @override
  Future<ReelSlice<Reel>> fetch(String? cursor) => repo.feed(tab, cursor: cursor);
}

final reelFeedProvider =
    AsyncNotifierProvider.autoDispose.family<ReelFeedController, ReelListState, ReelFeedTab>(ReelFeedController.new);

/// What a search / explore result list is for.
class ReelQuery {
  const ReelQuery({this.text, this.hashtag, this.categoryId, this.userId});

  final String? text, hashtag, userId;
  final int? categoryId;

  bool get isEmpty =>
      (text?.trim().isEmpty ?? true) && hashtag == null && categoryId == null && userId == null;

  @override
  bool operator ==(Object other) =>
      other is ReelQuery &&
      other.text == text &&
      other.hashtag == hashtag &&
      other.categoryId == categoryId &&
      other.userId == userId;

  @override
  int get hashCode => Object.hash(text, hashtag, categoryId, userId);
}

class ReelSearchController extends ReelListController {
  ReelSearchController(this.query);

  final ReelQuery query;

  @override
  Future<ReelSlice<Reel>> fetch(String? cursor) => repo.search(
        query: query.text,
        hashtag: query.hashtag,
        categoryId: query.categoryId,
        userId: query.userId,
        cursor: cursor,
      );
}

final reelSearchProvider =
    AsyncNotifierProvider.autoDispose.family<ReelSearchController, ReelListState, ReelQuery>(ReelSearchController.new);

/// The member's own reels (any status) or their saved reels.
enum MyReelsList { mine, saved }

class MyReelsController extends ReelListController {
  MyReelsController(this.list);

  final MyReelsList list;

  @override
  Future<ReelSlice<Reel>> fetch(String? cursor) =>
      list == MyReelsList.mine ? repo.mine(page: cursor) : repo.saved(page: cursor);
}

final myReelsProvider =
    AsyncNotifierProvider.autoDispose.family<MyReelsController, ReelListState, MyReelsList>(MyReelsController.new);

/// A fixed list handed to the full-screen viewer (from a grid), or one reel
/// loaded by id (deep link / notification).
class ReelViewerController extends ReelListController {
  ReelViewerController(this.source);

  final ReelViewerSource source;

  @override
  Future<ReelSlice<Reel>> fetch(String? cursor) async {
    if (cursor != null) return const ReelSlice([], null);
    final initial = source.reels;
    if (initial != null && initial.isNotEmpty) return ReelSlice(initial, null);
    return ReelSlice([await repo.reel(source.reelId)], null);
  }
}

class ReelViewerSource {
  const ReelViewerSource(this.reelId, {this.reels});

  final String reelId;
  final List<Reel>? reels;

  @override
  bool operator ==(Object other) => other is ReelViewerSource && other.reelId == reelId && identical(other.reels, reels);

  @override
  int get hashCode => Object.hash(reelId, reels == null ? 0 : identityHashCode(reels));
}

final reelViewerProvider = AsyncNotifierProvider.autoDispose
    .family<ReelViewerController, ReelListState, ReelViewerSource>(ReelViewerController.new);

final reelExploreProvider = FutureProvider.autoDispose<ReelExplore>((ref) => ref.watch(reelsRepositoryProvider).explore());

// ── Comments ──────────────────────────────────────────────────────────────

class ReelCommentsState {
  const ReelCommentsState({this.items = const [], this.next, this.loadingMore = false});

  final List<ReelComment> items;
  final String? next;
  final bool loadingMore;
}

class ReelCommentsController extends AsyncNotifier<ReelCommentsState> {
  ReelCommentsController(this.reelId);

  final String reelId;

  ReelsRepository get _repo => ref.read(reelsRepositoryProvider);

  @override
  Future<ReelCommentsState> build() async {
    final page = await ref.watch(reelsRepositoryProvider).comments(reelId);
    return ReelCommentsState(items: page.items, next: page.next);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || current.next == null || current.loadingMore) return;
    state = AsyncData(ReelCommentsState(items: current.items, next: current.next, loadingMore: true));
    try {
      final page = await _repo.comments(reelId, cursor: current.next);
      if (ref.mounted) state = AsyncData(ReelCommentsState(items: [...current.items, ...page.items], next: page.next));
    } on ApiException {
      if (ref.mounted) state = AsyncData(ReelCommentsState(items: current.items, next: current.next));
      rethrow;
    }
  }

  /// Adds [text] at the top. Throws `ApiException`.
  Future<void> add(String text) async {
    final comment = await _repo.addComment(reelId, text.trim());
    final current = state.value ?? const ReelCommentsState();
    if (ref.mounted) state = AsyncData(ReelCommentsState(items: [comment, ...current.items], next: current.next));
  }

  /// Throws `ApiException`.
  Future<void> delete(String commentId) async {
    await _repo.deleteComment(commentId);
    final current = state.value ?? const ReelCommentsState();
    if (ref.mounted) {
      state = AsyncData(ReelCommentsState(items: [for (final c in current.items) if (c.id != commentId) c], next: current.next));
    }
  }
}

final reelCommentsProvider = AsyncNotifierProvider.autoDispose
    .family<ReelCommentsController, ReelCommentsState, String>(ReelCommentsController.new);

// ── Views ─────────────────────────────────────────────────────────────────

/// Reports each reel's watch time once per app session (the server also
/// de-duplicates per user per 24 h). Failures are ignored — a missed view
/// count must never interrupt watching.
class ReelViewTracker {
  ReelViewTracker(this._repo);

  final ReelsRepository _repo;
  final _reported = <String>{};

  void report(Reel reel, {required Duration watched, required bool completed, required int minWatchMs}) {
    if (!reel.isLive || reel.isOwner || _reported.contains(reel.id)) return;
    final ms = watched.inMilliseconds;
    if (!completed && ms < minWatchMs) return;
    _reported.add(reel.id);
    _repo.recordView(reel.id, watchMs: math.min(ms, 10 * 60 * 1000), completed: completed).catchError((Object _) {});
  }
}

final reelViewTrackerProvider = Provider<ReelViewTracker>((ref) => ReelViewTracker(ref.watch(reelsRepositoryProvider)));
