import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../core/config/app_config.dart';
import '../../../core/storage/token_storage.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../chat/data/chat_repository.dart';
import '../../feed/data/models/post_dtos.dart';
import '../../feed/domain/entities/post.dart';

typedef LikeEvent = ({String postId, int likeCount, String? actorId});
typedef CommentCountEvent = ({String postId, int commentCount, String? actorId});
typedef CommentCreatedEvent = ({PostComment comment, String postId, int commentCount, String? actorId});
typedef CommentDeletedEvent = ({String commentId, String postId, int commentCount});
typedef PostStatusEvent = ({String id, String status});

/// Live side of community posts and comments: the backend's `/community`
/// Socket.IO namespace, authenticated with the same access token as REST.
/// Controllers join the rooms they show (a community feed, a post's comments)
/// and listen to the streams; REST stays the source of truth, so listeners
/// reload on [reconnections] to catch up on anything missed while offline.
class CommunitySocket {
  CommunitySocket(this._config, this._storage, this._chatRepo);

  final AppConfig _config;
  final TokenStorage _storage;
  final ChatRepository _chatRepo;

  io.Socket? _socket;
  bool _hasConnectedBefore = false;
  DateTime _lastAuthProbe = DateTime.fromMillisecondsSinceEpoch(0);

  // Rooms the UI wants; re-joined on every (re)connect. Counted, because the
  // same room can be open in two places (e.g. a post's comments in two lists).
  final _communities = <String, int>{};
  final _posts = <String, int>{};

  final _postCreated = StreamController<Post>.broadcast();
  final _postUpdated = StreamController<Post>.broadcast();
  final _postRemoved = StreamController<String>.broadcast();
  final _postLikes = StreamController<LikeEvent>.broadcast();
  final _postComments = StreamController<CommentCountEvent>.broadcast();
  final _commentCreated = StreamController<CommentCreatedEvent>.broadcast();
  final _commentDeleted = StreamController<CommentDeletedEvent>.broadcast();
  final _postPending = StreamController<Post>.broadcast();
  final _postStatus = StreamController<PostStatusEvent>.broadcast();
  final _reconnections = StreamController<void>.broadcast();

  /// An approved post appeared in a joined community.
  Stream<Post> get postCreated => _postCreated.stream;
  Stream<Post> get postUpdated => _postUpdated.stream;

  /// A post left the public feed (deleted, rejected, or sent back for moderation); carries its id.
  Stream<String> get postRemoved => _postRemoved.stream;
  Stream<LikeEvent> get postLikes => _postLikes.stream;
  Stream<CommentCountEvent> get postComments => _postComments.stream;
  Stream<CommentCreatedEvent> get commentCreated => _commentCreated.stream;
  Stream<CommentDeletedEvent> get commentDeleted => _commentDeleted.stream;

  /// Admins only: a post entered the approval queue.
  Stream<Post> get postPending => _postPending.stream;

  /// The author's (and admins') view of a post changing status: APPROVED, REJECTED, NEEDS_INFO, PENDING or DELETED.
  Stream<PostStatusEvent> get postStatus => _postStatus.stream;

  /// Fires on every reconnect after the first connect: reload what may have changed meanwhile.
  Stream<void> get reconnections => _reconnections.stream;

  bool get isConnected => _socket?.connected ?? false;

  void joinCommunity(String id) {
    _communities[id] = (_communities[id] ?? 0) + 1;
    if ((_communities[id] ?? 0) == 1) _emitJoin('community:join', id);
  }

  void leaveCommunity(String id) {
    if (!_release(_communities, id)) return;
    _socket?.emit('community:leave', {'id': id});
  }

  void joinPost(String id) {
    _posts[id] = (_posts[id] ?? 0) + 1;
    if ((_posts[id] ?? 0) == 1) _emitJoin('post:join', id);
  }

  void leavePost(String id) {
    if (!_release(_posts, id)) return;
    _socket?.emit('post:leave', {'id': id});
  }

  /// Drops one reference; true when it was the last one.
  static bool _release(Map<String, int> rooms, String id) {
    final n = (rooms[id] ?? 0) - 1;
    if (n > 0) {
      rooms[id] = n;
      return false;
    }
    return rooms.remove(id) != null;
  }

  void _emitJoin(String event, String id) {
    final socket = _socket;
    // Not connected yet: the connect handler joins everything wanted.
    if (socket == null || !socket.connected) return;
    socket.emitWithAck(event, {'id': id}, ack: (Object? res) {
      final r = _map(res);
      // Refused (hidden, left, deleted): stop trying to re-join it on reconnect.
      if (r != null && r['ok'] == false && r['code'] != 'RATE_LIMITED') {
        (event == 'community:join' ? _communities : _posts).remove(id);
      }
    });
  }

  void connect() {
    if (_socket != null) return;
    final socket = io.io(
      '${_config.socketBaseUrl}/community',
      io.OptionBuilder().setTransports(['websocket']).disableAutoConnect().build(),
    );
    // A function, so every (re)connect reads the current token rather than a stale one.
    socket.auth = (void Function(Map<String, dynamic>) cb) {
      _storage.read().then((t) => cb({'token': t?.accessToken}));
    };

    socket.onConnect((_) {
      _communities.keys.toList().forEach((id) => _emitJoin('community:join', id));
      _posts.keys.toList().forEach((id) => _emitJoin('post:join', id));
      if (_hasConnectedBefore) _reconnections.add(null);
      _hasConnectedBefore = true;
    });
    socket.onConnectError((e) {
      if (kDebugMode) debugPrint('[community] socket connect error: $e');
      // An expired access token is refreshed only by the REST layer: one cheap authenticated call
      // (at most every 30 s) lets it refresh, and the next reconnect reads the new token.
      final now = DateTime.now();
      if (now.difference(_lastAuthProbe) < const Duration(seconds: 30)) return;
      _lastAuthProbe = now;
      unawaited(_chatRepo.unreadCount().then((_) {}, onError: (Object _) {}));
    });

    _on(socket, 'post:created', (m) => _postCreated.add(_post(m['post'])!));
    _on(socket, 'post:updated', (m) => _postUpdated.add(_post(m['post'])!));
    _on(socket, 'post:removed', (m) => _postRemoved.add('${m['id']}'));
    _on(socket, 'post:likes', (m) => _postLikes.add((
          postId: '${m['postId']}',
          likeCount: (m['likeCount'] as num).toInt(),
          actorId: m['actorId'] as String?,
        )));
    _on(socket, 'post:comments', (m) => _postComments.add((
          postId: '${m['postId']}',
          commentCount: (m['commentCount'] as num).toInt(),
          actorId: m['actorId'] as String?,
        )));
    _on(socket, 'comment:created', (m) {
      final raw = _map(m['comment'])!;
      _commentCreated.add((
        comment: CommentDto.fromJson(raw).toEntity(),
        postId: '${raw['postId']}',
        commentCount: (m['commentCount'] as num).toInt(),
        actorId: m['actorId'] as String?,
      ));
    });
    _on(socket, 'post:pending', (m) => _postPending.add(_post(m['post'])!));
    _on(socket, 'post:status', (m) => _postStatus.add((id: '${m['id']}', status: '${m['status']}')));
    _on(socket, 'comment:deleted', (m) => _commentDeleted.add((
          commentId: '${m['commentId']}',
          postId: '${m['postId']}',
          commentCount: (m['commentCount'] as num).toInt(),
        )));

    _socket = socket..connect();
  }

  // A malformed event must never take the app down.
  void _on(io.Socket socket, String event, void Function(Map<String, dynamic>) handle) {
    socket.on(event, (d) {
      final m = _map(d);
      if (m == null) return;
      try {
        handle(m);
      } catch (e) {
        if (kDebugMode) debugPrint('[community] bad $event payload: $e');
      }
    });
  }

  static Post? _post(Object? d) {
    final m = _map(d);
    return m == null ? null : PostDto.fromJson(m).toEntity();
  }

  static Map<String, dynamic>? _map(Object? d) => d is Map ? d.cast<String, dynamic>() : null;

  void disconnect() {
    _socket?.dispose();
    _socket = null;
    _hasConnectedBefore = false;
  }

  Future<void> dispose() async {
    disconnect();
    await Future.wait([
      _postCreated.close(),
      _postUpdated.close(),
      _postRemoved.close(),
      _postLikes.close(),
      _postComments.close(),
      _commentCreated.close(),
      _commentDeleted.close(),
      _postPending.close(),
      _postStatus.close(),
      _reconnections.close(),
    ]);
  }
}

/// Opens the socket while signed in and closes it on sign-out. Created lazily
/// by the first controller that listens to it, then lives for the session.
final communitySocketProvider = Provider<CommunitySocket>((ref) {
  final socket = CommunitySocket(
    ref.watch(appConfigProvider),
    ref.watch(tokenStorageProvider),
    ref.watch(chatRepositoryProvider),
  );
  ref.listen(currentUserProvider, (_, user) {
    user == null ? socket.disconnect() : socket.connect();
  }, fireImmediately: true);
  ref.onDispose(socket.dispose);
  return socket;
});
