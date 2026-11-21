import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../chat/data/chat_repository.dart';
import '../../chat/data/chat_socket.dart';
import 'community_chat_repository.dart';

typedef CommunityTypingEvent = ({String communityId, String userId, String? name, bool typing});
typedef CommunityReadEvent = ({String communityId, String readerId, DateTime? readAt, DateTime? previousReadAt});

/// Live side of community group chat: `cchat:*` events on the same `/chat`
/// connection as one-to-one chat. The screen joins the room it shows and
/// listens to the streams; REST stays the source of truth, so it reloads on
/// [reconnections] to catch up.
class CommunityChatSocket {
  CommunityChatSocket(this._chat) {
    _chat.bind(_attach);
  }

  final ChatSocket _chat;

  /// Rooms the UI wants, re-joined on every (re)connect.
  final _rooms = <String>{};

  final _messages = StreamController<CommunityChatMessage>.broadcast();
  final _updates = StreamController<CommunityChatMessage>.broadcast();
  final _reads = StreamController<CommunityReadEvent>.broadcast();
  final _typing = StreamController<CommunityTypingEvent>.broadcast();
  final _closed = StreamController<String>.broadcast();
  final _banned = StreamController<String>.broadcast();
  final _reconnections = StreamController<void>.broadcast();

  Stream<CommunityChatMessage> get messages => _messages.stream;

  /// Edited or deleted (by the sender or a moderator).
  Stream<CommunityChatMessage> get updates => _updates.stream;
  Stream<CommunityReadEvent> get reads => _reads.stream;
  Stream<CommunityTypingEvent> get typing => _typing.stream;

  /// The owner or an admin turned a community's chat off; carries the community id.
  Stream<String> get closed => _closed.stream;

  /// This user was removed from a community's chat; carries the community id.
  Stream<String> get banned => _banned.stream;

  /// Fires on every (re)connect: reload what may have changed meanwhile.
  Stream<void> get reconnections => _reconnections.stream;

  static Map<String, dynamic>? _map(Object? d) => d is Map ? d.cast<String, dynamic>() : null;

  void _attach(io.Socket socket) {
    socket.on('cchat:message', (d) {
      final m = _map(d);
      if (m != null) _messages.add(CommunityChatMessage.fromJson(m));
    });
    socket.on('cchat:updated', (d) {
      final m = _map(d);
      if (m != null) _updates.add(CommunityChatMessage.fromJson(m));
    });
    socket.on('cchat:read', (d) {
      final m = _map(d);
      if (m == null) return;
      _reads.add((
        communityId: '${m['communityId']}',
        readerId: '${m['readerId']}',
        readAt: DateTime.tryParse('${m['readAt']}'),
        previousReadAt: DateTime.tryParse('${m['previousReadAt']}'),
      ));
    });
    socket.on('cchat:typing', (d) {
      final m = _map(d);
      if (m == null) return;
      _typing.add((
        communityId: '${m['communityId']}',
        userId: '${m['userId']}',
        name: m['displayName'] as String?,
        typing: m['typing'] == true,
      ));
    });
    socket.on('cchat:closed', (d) {
      final id = _map(d)?['communityId'];
      if (id != null) _closed.add('$id');
    });
    socket.on('cchat:banned', (d) {
      final id = _map(d)?['communityId'];
      if (id != null) {
        _rooms.remove('$id');
        _banned.add('$id');
      }
    });
    // Rooms are per connection: join them again whenever the socket (re)connects.
    socket.onConnect((_) {
      _rejoin();
      _reconnections.add(null);
    });
  }

  void _rejoin() {
    for (final id in _rooms.toList()) {
      unawaited(_emitJoin(id));
    }
  }

  Future<void> _emitJoin(String communityId) async {
    try {
      await _chat.emitAck('cchat:join', {'communityId': communityId});
    } catch (_) {
      // Not joined: live updates are missing, but REST still works and the next reconnect retries.
    }
  }

  void join(String communityId) {
    _rooms.add(communityId);
    unawaited(_emitJoin(communityId));
  }

  void leave(String communityId) {
    if (!_rooms.remove(communityId)) return;
    _chat.emitQuiet('cchat:leave', {'communityId': communityId});
  }

  void setTyping(String communityId, {required bool typing}) =>
      _chat.emitQuiet('cchat:typing', {'communityId': communityId, 'typing': typing});

  /// Sends over the socket (acknowledged), or REST when offline or on timeout.
  Future<CommunityChatMessage> send(
    CommunityChatRepository repo,
    String communityId,
    String text, {
    String? replyToId,
    List<String> mentionIds = const [],
    ChatAttachment? attachment,
  }) async {
    final clientId = ChatSocket.newClientId();
    Future<CommunityChatMessage> viaRest() => repo.send(
          communityId,
          text,
          replyToId: replyToId,
          mentionIds: mentionIds,
          attachment: attachment,
          clientId: clientId,
        );
    final pending = _chat.emitAck('cchat:send', {
      'communityId': communityId,
      'text': text.trim(),
      'replyToId': ?replyToId,
      'mentionIds': mentionIds,
      'attachment': ?attachment?.toJson(),
      'clientId': clientId,
    });
    if (pending == null) return viaRest();
    try {
      final r = _map(await pending);
      final data = _map(r?['data']);
      if (r?['ok'] == true && data != null) return CommunityChatMessage.fromJson(data);
      throw StateError('${r?['error'] ?? 'send failed'}');
    } on TimeoutException {
      // Same clientId: if the first attempt reached the server this returns that message, not a copy.
      return viaRest();
    }
  }

  Future<void> dispose() async {
    await Future.wait([
      _messages.close(),
      _updates.close(),
      _reads.close(),
      _typing.close(),
      _closed.close(),
      _banned.close(),
      _reconnections.close(),
    ]);
  }
}

final communityChatSocketProvider = Provider<CommunityChatSocket>((ref) {
  final socket = CommunityChatSocket(ref.watch(chatSocketProvider));
  ref.onDispose(socket.dispose);
  return socket;
});

/// State of one community's chat for the current user (drives the Chat tab and its unread badge).
final communityChatStateProvider = FutureProvider.autoDispose.family<CommunityChatState, String>(
  (ref, communityId) => ref.watch(communityChatRepositoryProvider).state(communityId),
);
