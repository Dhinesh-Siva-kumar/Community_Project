import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../core/config/app_config.dart';
import '../../../core/storage/token_storage.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import 'chat_repository.dart';

typedef ReadReceipt = ({String conversationId, String readerId, DateTime? readAt});
typedef DeliveryReceipt = ({String conversationId, DateTime? deliveredAt});
typedef TypingEvent = ({String conversationId, String userId, bool typing});
typedef PresenceEvent = ({String userId, bool online, DateTime? lastActiveAt});

/// Live side of one-to-one chat: the backend's `/chat` Socket.IO namespace,
/// authenticated with the same access token as REST. Screens listen to the
/// streams; sending falls back to REST when the socket is down.
class ChatSocket {
  ChatSocket(this._config, this._storage, this._repo);

  final AppConfig _config;
  final TokenStorage _storage;
  final ChatRepository _repo;

  io.Socket? _socket;
  DateTime _lastAuthProbe = DateTime.fromMillisecondsSinceEpoch(0);

  /// Random key identifying one send, so a retry (ack timeout -> REST) can't post the message twice.
  static String newClientId() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  final _messages = StreamController<ChatMessage>.broadcast();
  final _reads = StreamController<ReadReceipt>.broadcast();
  final _deliveries = StreamController<DeliveryReceipt>.broadcast();
  final _typing = StreamController<TypingEvent>.broadcast();
  final _updates = StreamController<ChatMessage>.broadcast();
  final _presence = StreamController<PresenceEvent>.broadcast();
  final _connected = StreamController<void>.broadcast();
  final _requests = StreamController<void>.broadcast();

  /// Sent or received messages, including ones from the user's other devices.
  Stream<ChatMessage> get messages => _messages.stream;
  Stream<ReadReceipt> get reads => _reads.stream;
  Stream<DeliveryReceipt> get deliveries => _deliveries.stream;
  Stream<TypingEvent> get typing => _typing.stream;

  /// A message was edited or deleted (by either side, on any device).
  Stream<ChatMessage> get updates => _updates.stream;

  /// Someone the user has a conversation with came online or went offline.
  Stream<PresenceEvent> get presence => _presence.stream;

  /// A message request arrived or was accepted / declined / re-opened (either side).
  Stream<void> get requests => _requests.stream;

  /// Fires on the first connect and every reconnect, so listeners can resync.
  Stream<void> get connections => _connected.stream;

  bool get isConnected => _socket?.connected ?? false;

  final _binders = <void Function(io.Socket)>[];

  /// Lets another feature (community group chat) attach its own events to this
  /// connection. [binder] runs now if the socket exists and again for every new
  /// socket (sign-out then sign-in builds a fresh one).
  void bind(void Function(io.Socket socket) binder) {
    _binders.add(binder);
    final s = _socket;
    if (s != null) binder(s);
  }

  /// Sends [event] with an ack; null while offline.
  Future<Object?>? emitAck(String event, Map<String, dynamic> data) {
    final socket = _socket;
    if (socket == null || !socket.connected) return null;
    final done = Completer<Object?>();
    socket.emitWithAck(event, data, ack: (Object? res) => done.complete(res));
    return done.future.timeout(const Duration(seconds: 10));
  }

  /// Fire-and-forget emit (typing hints); dropped while offline.
  void emitQuiet(String event, Map<String, dynamic> data) {
    if (isConnected) _socket!.emit(event, data);
  }

  void connect() {
    if (_socket != null) return;
    final socket = io.io(
      '${_config.socketBaseUrl}/chat',
      io.OptionBuilder().setTransports(['websocket']).disableAutoConnect().build(),
    );
    // A function, so every (re)connect reads the current token rather than a
    // stale one captured at the first connect.
    socket.auth = (void Function(Map<String, dynamic>) cb) {
      _storage.read().then((t) => cb({'token': t?.accessToken}));
    };

    socket.onConnect((_) => _connected.add(null));
    socket.on('chat:message', (d) {
      final m = _map(d);
      if (m != null) _messages.add(ChatMessage.fromJson(m));
    });
    socket.on('chat:read', (d) {
      final m = _map(d);
      if (m == null) return;
      _reads.add((
        conversationId: '${m['conversationId']}',
        readerId: '${m['readerId']}',
        readAt: DateTime.tryParse('${m['readAt']}'),
      ));
    });
    socket.on('chat:delivered', (d) {
      final m = _map(d);
      if (m == null) return;
      _deliveries.add((conversationId: '${m['conversationId']}', deliveredAt: DateTime.tryParse('${m['deliveredAt']}')));
    });
    socket.on('chat:typing', (d) {
      final m = _map(d);
      if (m == null) return;
      _typing.add((conversationId: '${m['conversationId']}', userId: '${m['userId']}', typing: m['typing'] == true));
    });
    socket.on('chat:updated', (d) {
      final m = _map(d);
      if (m != null) _updates.add(ChatMessage.fromJson(m));
    });
    socket.on('chat:request', (_) => _requests.add(null));
    socket.on('chat:request-updated', (_) => _requests.add(null));
    socket.on('chat:presence', (d) {
      final m = _map(d);
      if (m == null) return;
      _presence.add((
        userId: '${m['userId']}',
        online: m['online'] == true,
        lastActiveAt: DateTime.tryParse('${m['lastActiveAt']}'),
      ));
    });
    socket.onConnectError((e) {
      if (kDebugMode) debugPrint('[chat] socket connect error: $e');
      // A rejected handshake usually means an expired access token, and only REST refreshes it. One cheap
      // authenticated call (at most every 30 s) lets the REST layer refresh; the next reconnect reads the new token.
      final now = DateTime.now();
      if (now.difference(_lastAuthProbe) < const Duration(seconds: 30)) return;
      _lastAuthProbe = now;
      unawaited(_repo.unreadCount().then((_) {}, onError: (Object _) {}));
    });

    for (final b in _binders) {
      b(socket);
    }
    _socket = socket..connect();
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
  }

  Future<void> dispose() async {
    disconnect();
    await Future.wait([_messages.close(), _reads.close(), _deliveries.close(), _typing.close(), _updates.close(), _presence.close(), _connected.close(), _requests.close()]);
  }

  static Map<String, dynamic>? _map(Object? d) => d is Map ? d.cast<String, dynamic>() : null;

  /// Sends over the socket (acknowledged by the server), or REST when offline.
  Future<ChatMessage> send(String conversationId, String text, {String? reelId, ChatAttachment? attachment}) async {
    final clientId = newClientId();
    final socket = _socket;
    if (socket == null || !socket.connected) {
      return _repo.send(conversationId, text, reelId: reelId, attachment: attachment, clientId: clientId);
    }

    final done = Completer<ChatMessage>();
    socket.emitWithAck('chat:send', {
      'conversationId': conversationId,
      'text': text.trim(),
      'reelId': ?reelId,
      'attachment': ?attachment?.toJson(),
      'clientId': clientId,
    }, ack: (Object? res) {
      final r = _map(res);
      final data = _map(r?['data']);
      if (r?['ok'] == true && data != null) {
        done.complete(ChatMessage.fromJson(data));
      } else {
        done.completeError(StateError('${r?['error'] ?? 'send failed'}'));
      }
    });
    try {
      return await done.future.timeout(const Duration(seconds: 10));
    } on TimeoutException {
      // Same clientId: if the first attempt did reach the server, it returns that message rather than a copy.
      return _repo.send(conversationId, text, reelId: reelId, attachment: attachment, clientId: clientId);
    }
  }

  void markRead(String conversationId) {
    if (isConnected) {
      _socket!.emit('chat:read', {'conversationId': conversationId});
    } else {
      unawaited(_repo.markRead(conversationId).catchError((Object _) {}));
    }
  }

  void setTyping(String conversationId, {required bool typing}) {
    if (isConnected) _socket!.emit('chat:typing', {'conversationId': conversationId, 'typing': typing});
  }
}

/// Opens the socket while signed in and closes it on sign-out. Watch it once
/// near the app root (see `TamilyaApp`) so it is alive for the whole session.
final chatSocketProvider = Provider<ChatSocket>((ref) {
  // Chat switched off on the server: never open the socket (see chatEnabledProvider).
  final enabled = ref.watch(chatEnabledProvider).value ?? false;
  final socket = ChatSocket(
    ref.watch(appConfigProvider),
    ref.watch(tokenStorageProvider),
    ref.watch(chatRepositoryProvider),
  );
  ref.listen(currentUserProvider, (_, user) {
    user == null || !enabled ? socket.disconnect() : socket.connect();
  }, fireImmediately: true);
  ref.onDispose(socket.dispose);
  return socket;
});
