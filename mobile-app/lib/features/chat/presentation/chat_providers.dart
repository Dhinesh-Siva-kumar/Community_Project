import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/chat_repository.dart';
import '../data/chat_socket.dart';

/// Re-runs [ref]'s provider whenever the chat socket reports something that
/// changes the inbox (new message, read receipt, reconnect).
void _refreshOnChatEvents(Ref ref) {
  final socket = ref.watch(chatSocketProvider);
  final subs = <StreamSubscription<Object?>>[
    socket.messages.listen((_) => ref.invalidateSelf()),
    socket.reads.listen((_) => ref.invalidateSelf()),
    socket.updates.listen((_) => ref.invalidateSelf()),
    socket.presence.listen((_) => ref.invalidateSelf()),
    socket.connections.listen((_) => ref.invalidateSelf()),
  ];
  ref.onDispose(() {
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

/// Total unread messages (for badges).
final chatUnreadProvider = FutureProvider.autoDispose<int>((ref) {
  _refreshOnChatEvents(ref);
  return ref.watch(chatRepositoryProvider).unreadCount();
});
