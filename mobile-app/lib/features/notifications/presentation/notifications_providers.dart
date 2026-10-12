import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/json_utils.dart';
import '../../../core/widgets/paged_list.dart';
import '../data/notifications_repository_impl.dart';
import '../domain/notifications_repository.dart';

/// Unread badge on the app-bar bell. Refreshed by pull-to-refresh and
/// whenever notifications are read.
final unreadNotificationCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(notificationsRepositoryProvider).getUnreadCount(),
);

class NotificationsController extends PagedController<AppNotification> {
  NotificationsRepository get _repo => ref.read(notificationsRepositoryProvider);

  @override
  Future<Paged<AppNotification>> fetchPage(int page) => _repo.list(page: page);

  /// Optimistic; a failure is ignored (the item just stays unread next load).
  Future<void> markRead(String id) async {
    updateItems((items) => [for (final n in items) n.id == id ? n.markedRead() : n]);
    try {
      await _repo.markRead(id);
    } finally {
      ref.invalidate(unreadNotificationCountProvider);
    }
  }

  /// Throws `ApiException` (after restoring the list).
  Future<void> markAllRead() async {
    final before = state.value?.items;
    updateItems((items) => [for (final n in items) n.markedRead()]);
    try {
      await _repo.markAllRead();
    } catch (_) {
      if (before != null) updateItems((_) => before);
      rethrow;
    } finally {
      ref.invalidate(unreadNotificationCountProvider);
    }
  }
}

final notificationsListProvider = AsyncNotifierProvider.autoDispose<NotificationsController,
    Paged<AppNotification>>(NotificationsController.new);
