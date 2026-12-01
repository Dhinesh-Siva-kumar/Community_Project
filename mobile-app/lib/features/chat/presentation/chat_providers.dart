import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/chat_repository.dart';
import '../data/chat_socket.dart';

/// Bumped by Chat settings' "Message requests" row so the inbox switches to
/// its Requests filter when the user comes back to it.
class InboxRequestsJump extends Notifier<int> {
  @override
  int build() => 0;

  void jump() => state++;
}

final inboxRequestsJumpProvider = NotifierProvider<InboxRequestsJump, int>(InboxRequestsJump.new);

/// Re-runs [ref]'s provider whenever the chat socket reports something that
/// changes the inbox (new message, read receipt, reconnect).
void _refreshOnChatEvents(Ref ref) {
  final socket = ref.watch(chatSocketProvider);
  // Bursts (a batch of read receipts, several partners coming online) become one refetch instead of one each.
  Timer? pending;
  void refreshSoon() {
    pending?.cancel();
    pending = Timer(const Duration(milliseconds: 400), ref.invalidateSelf);
  }

  final subs = <StreamSubscription<Object?>>[
    socket.messages.listen((_) => refreshSoon()),
    socket.reads.listen((_) => refreshSoon()),
    socket.updates.listen((_) => refreshSoon()),
    socket.presence.listen((_) => refreshSoon()),
    socket.connections.listen((_) => refreshSoon()),
    socket.requests.listen((_) => refreshSoon()),
  ];
  ref.onDispose(() {
    pending?.cancel();
    for (final s in subs) {
      unawaited(s.cancel());
    }
  });
}

/// Inbox: one row per conversation, newest first.
final chatConversationsProvider = FutureProvider.autoDispose<List<ChatConversation>>((ref) {
  _refreshOnChatEvents(ref);
  return ref.watch(chatRepositoryProvider).conversations();
});

/// Incoming message requests waiting for an answer (Accept / Decline / Block).
final chatRequestsProvider = FutureProvider.autoDispose<List<ChatConversation>>((ref) {
  _refreshOnChatEvents(ref);
  return ref.watch(chatRepositoryProvider).requests();
});

/// Number of waiting message requests (for the Requests chip badge).
final chatRequestCountProvider = FutureProvider.autoDispose<int>((ref) {
  _refreshOnChatEvents(ref);
  return ref.watch(chatRepositoryProvider).requestCount();
});

/// Total unread messages (for badges).
final chatUnreadProvider = FutureProvider.autoDispose<int>((ref) {
  if (!(ref.watch(chatEnabledProvider).value ?? false)) return Future.value(0);
  _refreshOnChatEvents(ref);
  return ref.watch(chatRepositoryProvider).unreadCount();
});
