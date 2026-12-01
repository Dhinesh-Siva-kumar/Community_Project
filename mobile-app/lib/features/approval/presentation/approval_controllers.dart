import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/json_utils.dart';
import '../../../core/widgets/paged_list.dart';
import '../../admin_dashboard/presentation/controllers/admin_dashboard_providers.dart';
import '../../community/data/community_socket.dart';
import '../../community/domain/entities/community.dart';
import '../../feed/domain/entities/post.dart';
import '../../listings/domain/listing.dart';
import '../data/approval_repository_impl.dart';
import '../domain/approval_repository.dart';

/// A pending queue: after a successful review the item leaves the list and
/// the dashboard counters refresh.
abstract class _QueueController<T> extends PagedController<T> {
  ApprovalRepository get repo => ref.read(approvalRepositoryProvider);

  String idOf(T item);

  Future<void> send(String id, ReviewAction action, String? reason);

  /// Throws `ApiException` (the item stays in the list).
  Future<void> review(String id, ReviewAction action, {String? reason}) async {
    await send(id, action, reason);
    updateItems((items) => [for (final i in items) if (idOf(i) != id) i]);
    ref
      ..invalidate(approvalPendingCountProvider)
      ..invalidate(adminStatsProvider);
  }
}

class PendingPostsController extends _QueueController<Post> {
  /// Live queue: a new submission, or another admin's review, reloads the list
  /// (debounced, so a burst of events causes one reload).
  @override
  Future<Paged<Post>> build() {
    final socket = ref.read(communitySocketProvider);
    Timer? debounce;
    void changed([Object? _]) {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 600), () {
        if (ref.mounted) unawaited(refresh());
      });
    }

    final subs = [
      socket.postPending.listen(changed),
      socket.postStatus.listen(changed),
      socket.reconnections.listen(changed),
    ];
    ref.onDispose(() {
      debounce?.cancel();
      for (final s in subs) {
        unawaited(s.cancel());
      }
    });
    return fetchPage(1);
  }

  @override
  Future<Paged<Post>> fetchPage(int page) => repo.pendingPosts(page: page);

  @override
  String idOf(Post item) => item.id;

  @override
  Future<void> send(String id, ReviewAction action, String? reason) =>
      repo.reviewPost(id, action, reason: reason);
}

final pendingPostsProvider = AsyncNotifierProvider.autoDispose<PendingPostsController,
    Paged<Post>>(PendingPostsController.new);

class PendingCommunitiesController extends _QueueController<Community> {
  @override
  Future<Paged<Community>> fetchPage(int page) => repo.pendingCommunities(page: page);

  @override
  String idOf(Community item) => item.id;

  @override
  Future<void> send(String id, ReviewAction action, String? reason) =>
      repo.reviewCommunity(id, action, reason: reason);

  /// Request-more-info keeps the row (now read-only) rather than removing it.
  @override
  Future<void> review(String id, ReviewAction action, {String? reason}) async {
    if (action != ReviewAction.requestInfo) return super.review(id, action, reason: reason);
    await send(id, action, reason);
    updateItems((items) => [
          for (final c in items)
            c.id == id ? c.copyWith(status: 'NEEDS_INFO', rejectionReason: reason) : c,
        ]);
    ref
      ..invalidate(approvalPendingCountProvider)
      ..invalidate(adminStatsProvider);
  }
}

final pendingCommunitiesProvider = AsyncNotifierProvider.autoDispose<PendingCommunitiesController,
    Paged<Community>>(PendingCommunitiesController.new);

class PendingListingsController extends _QueueController<Listing> {
  PendingListingsController(this.kind);

  final ListingKind kind;

  @override
  Future<Paged<Listing>> fetchPage(int page) => repo.pendingListings(kind, page: page);

  @override
  String idOf(Listing item) => item.id;

  @override
  Future<void> send(String id, ReviewAction action, String? reason) =>
      repo.reviewListing(kind, id, action, reason: reason);
}

final pendingListingsProvider = AsyncNotifierProvider.autoDispose
    .family<PendingListingsController, Paged<Listing>, ListingKind>(PendingListingsController.new);

class StudentQueueController extends PagedController<StudentQueueItem> {
  StudentQueueController(this.mentors);

  /// Mentor applications instead of student verification.
  final bool mentors;

  ApprovalRepository get _repo => ref.read(approvalRepositoryProvider);

  @override
  Future<Paged<StudentQueueItem>> fetchPage(int page) => _repo.studentQueue(mentors: mentors, page: page);

  /// Throws `ApiException`. Requesting info keeps the student (read-only).
  Future<void> review(StudentQueueItem s, {required bool approve, String? reason}) async {
    await _repo.reviewStudent(s.userId, mentor: mentors, approve: approve, reason: reason);
    updateItems((items) => [
          for (final i in items)
            if (i.userId != s.userId)
              i
            else if (!approve && !mentors)
              StudentQueueItem(
                userId: i.userId,
                name: i.name,
                email: i.email,
                university: i.university,
                course: i.course,
                country: i.country,
                shortIntro: i.shortIntro,
                needsInfo: true,
                reason: reason,
              ),
        ]);
    ref
      ..invalidate(approvalPendingCountProvider)
      ..invalidate(adminStatsProvider);
  }
}

final studentQueueProvider = AsyncNotifierProvider.autoDispose
    .family<StudentQueueController, Paged<StudentQueueItem>, bool>(StudentQueueController.new);
