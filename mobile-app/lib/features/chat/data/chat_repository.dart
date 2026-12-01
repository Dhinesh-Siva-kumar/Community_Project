import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/utils/date_utils.dart';

/// Random key for an idempotent write (mirrors `ChatSocket.newClientId`, duplicated here
/// rather than imported to avoid a circular import — `chat_socket.dart` already imports this file).
String _newClientId() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

/// Tick state of a message the user sent.
enum MessageStatus { sent, delivered, read }

/// How many messages one page of a conversation holds (the API's default).
const chatPageSize = 30;

const chatInboxPageSize = 30;

class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.otherUserId,
    required this.otherName,
    this.otherAvatar,
    this.lastMessage,
    this.lastMessageAt,
    this.unread = 0,
    this.online = false,
    this.lastActiveAt,
    this.otherChatAllowed = true,
    this.muted = false,
    this.requestStatus = 'ACCEPTED',
    this.requestedByMe = false,
  });

  factory ChatConversation.fromJson(Map<String, dynamic> j) {
    final other = (j['otherUser'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ChatConversation(
      id: '${j['id']}',
      otherUserId: '${other['id']}',
      otherName: (other['displayName'] as String?) ?? 'Member',
      otherAvatar: other['avatar'] as String?,
      lastMessage: j['lastMessagePreview'] as String?,
      lastMessageAt: parseServerDate(j['lastMessageAt'] as String?),
      unread: (j['unreadCount'] as num?)?.toInt() ?? 0,
      online: other['online'] == true,
      lastActiveAt: parseServerDate(other['lastActiveAt'] as String?),
      otherChatAllowed: other['chatAllowed'] != false,
      muted: j['muted'] == true,
      requestStatus: (j['requestStatus'] as String?) ?? 'ACCEPTED',
      requestedByMe: j['requestedByMe'] == true,
    );
  }

  final String id, otherUserId, otherName;
  final String? otherAvatar, lastMessage;
  final DateTime? lastMessageAt, lastActiveAt;
  final int unread;

  /// The other person has the app open right now.
  final bool online;

  /// false = the other member turned chat off; the composer is locked.
  final bool otherChatAllowed;

  /// Push is silenced for this conversation (this user only).
  final bool muted;

  /// Message-request state: `PENDING` until the recipient accepts (or replies), `DECLINED` refuses the sender.
  final String requestStatus;

  /// True when this user sent the request (so it is waiting on the other member).
  final bool requestedByMe;

  /// The other member asked to message me and I haven't answered yet.
  bool get isIncomingRequest => requestStatus == 'PENDING' && !requestedByMe;

  /// I sent a request that is not accepted yet: plain text only, one message.
  bool get isPendingOutgoing => requestStatus == 'PENDING' && requestedByMe;

  /// The other member declined my request.
  bool get isDeclinedByThem => requestStatus == 'DECLINED' && requestedByMe;

  ChatConversation copyWith({
    String? lastMessage,
    DateTime? lastMessageAt,
    int? unread,
    bool? online,
    DateTime? lastActiveAt,
    bool? muted,
    String? requestStatus,
  }) =>
      ChatConversation(
        id: id,
        otherUserId: otherUserId,
        otherName: otherName,
        otherAvatar: otherAvatar,
        lastMessage: lastMessage ?? this.lastMessage,
        lastMessageAt: lastMessageAt ?? this.lastMessageAt,
        unread: unread ?? this.unread,
        online: online ?? this.online,
        lastActiveAt: lastActiveAt ?? this.lastActiveAt,
        otherChatAllowed: otherChatAllowed,
        muted: muted ?? this.muted,
        requestStatus: requestStatus ?? this.requestStatus,
        requestedByMe: requestedByMe,
      );
}

/// A reel sent in a chat from its Share menu. [available] is false once the
/// reel is no longer public (hidden, deleted, made private).
class SharedReelCard {
  const SharedReelCard({
    required this.id,
    required this.available,
    this.caption,
    this.coverUrl,
    this.durationMs,
    this.authorName,
  });

  factory SharedReelCard.fromJson(Map<String, dynamic> j) {
    final user = (j['user'] as Map?)?.cast<String, dynamic>();
    final name = (user?['displayName'] as String?)?.trim();
    return SharedReelCard(
      id: '${j['id']}',
      available: j['available'] == true,
      caption: j['caption'] as String?,
      coverUrl: j['coverUrl'] as String?,
      durationMs: (j['durationMs'] as num?)?.toInt(),
      authorName: (name == null || name.isEmpty) ? (user?['userName'] as String?) : name,
    );
  }

  final String id;
  final bool available;
  final String? caption, coverUrl, authorName;
  final int? durationMs;
}

/// What a message carries besides text. A photo is public (`/uploads/chat/...`); a video or
/// document is private and arrives as a short-lived tokenised stream URL.
class ChatAttachment {
  const ChatAttachment({required this.url, this.name, this.type = 'image', this.size, this.mime, this.thumbnail});

  factory ChatAttachment.fromJson(Map<String, dynamic> j) => ChatAttachment(
        url: '${j['url']}',
        name: j['name'] as String?,
        // Older rows and clients have no type: they are photos.
        type: (j['type'] as String?) ?? 'image',
        size: (j['size'] as num?)?.toInt(),
        mime: j['mime'] as String?,
        thumbnail: j['thumbnail'] as String?,
      );

  final String url;
  final String? name;

  /// `image`, `video` or `file`.
  final String type;
  final int? size;
  final String? mime;

  /// Preview frame of a video as a `data:image/jpeg;base64,...` URI, when the server could extract one.
  final String? thumbnail;

  bool get isImage => type == 'image';
  bool get isVideo => type == 'video';
  bool get isFile => type == 'file';

  Map<String, dynamic> toJson() => {'url': url, 'name': ?name, 'type': type};
}

/// "1.2 MB" style size for a file card.
String formatFileSize(int? bytes) {
  if (bytes == null || bytes <= 0) return '';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.text,
    this.createdAt,
    this.deliveredAt,
    this.readAt,
    this.editedAt,
    this.deletedAt,
    this.attachment,
    this.sharedReel,
    this.forwardedFromId,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: '${j['id']}',
        conversationId: '${j['conversationId']}',
        senderId: '${j['senderId']}',
        text: (j['text'] as String?) ?? '',
        createdAt: parseServerDate(j['createdAt'] as String?),
        deliveredAt: parseServerDate(j['deliveredAt'] as String?),
        readAt: parseServerDate(j['readAt'] as String?),
        editedAt: parseServerDate(j['editedAt'] as String?),
        deletedAt: parseServerDate(j['deletedAt'] as String?),
        attachment: j['attachment'] is Map
            ? ChatAttachment.fromJson((j['attachment'] as Map).cast<String, dynamic>())
            : null,
        sharedReel: j['sharedReel'] is Map
            ? SharedReelCard.fromJson((j['sharedReel'] as Map).cast<String, dynamic>())
            : null,
        forwardedFromId: (j['forwardedFrom'] as Map?)?['id'] as String?,
      );

  final String id, conversationId, senderId, text;
  final DateTime? createdAt, deliveredAt, readAt, editedAt, deletedAt;
  final ChatAttachment? attachment;
  final SharedReelCard? sharedReel;

  /// Set when this message was created by forwarding another one; no sender/conversation attribution is exposed.
  final String? forwardedFromId;

  bool get isDeleted => deletedAt != null;
  bool get isForwarded => forwardedFromId != null;

  MessageStatus get status =>
      readAt != null ? MessageStatus.read : (deliveredAt != null ? MessageStatus.delivered : MessageStatus.sent);

  ChatMessage copyWith({DateTime? deliveredAt, DateTime? readAt}) => ChatMessage(
        id: id,
        conversationId: conversationId,
        senderId: senderId,
        text: text,
        createdAt: createdAt,
        deliveredAt: deliveredAt ?? this.deliveredAt,
        readAt: readAt ?? this.readAt,
        editedAt: editedAt,
        deletedAt: deletedAt,
        attachment: attachment,
        sharedReel: sharedReel,
        forwardedFromId: forwardedFromId,
      );
}

/// Outcome of forwarding to one conversation (`POST /chat/messages/:id/forward`).
class ForwardResult {
  const ForwardResult({required this.conversationId, required this.status, this.message, this.errorMessage});

  factory ForwardResult.fromJson(Map<String, dynamic> j) => ForwardResult(
        conversationId: '${j['conversationId']}',
        status: '${j['status']}',
        message: j['message'] is Map ? ChatMessage.fromJson((j['message'] as Map).cast<String, dynamic>()) : null,
        errorMessage: (j['error'] as Map?)?['message'] as String?,
      );

  final String conversationId;
  final String status;
  final ChatMessage? message;
  final String? errorMessage;

  bool get sent => status == 'sent';
}

/// Someone to start a conversation with (`GET /users/members` and `/users/members/suggestions`).
class ChatContact {
  const ChatContact({
    required this.id,
    required this.name,
    this.avatar,
    this.subtitle,
    this.online = false,
    this.sharedCommunities = 0,
  });

  factory ChatContact.fromJson(Map<String, dynamic> j) {
    String? s(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
    final place = [s(j['city']), s(j['country'])].whereType<String>().join(', ');
    return ChatContact(
      id: '${j['id']}',
      name: s(j['displayName']) ?? s(j['userName']) ?? 'Member',
      avatar: s(j['avatar']),
      subtitle: s(j['occupation']) ?? (place.isEmpty ? null : place),
      online: j['online'] == true,
      sharedCommunities: (j['sharedCommunities'] as num?)?.toInt() ?? 0,
    );
  }

  final String id, name;
  final String? avatar, subtitle;
  final bool online;
  final int sharedCommunities;
}

/// One-to-one chat REST API (`/api/chat`). Every method throws `ApiException`.
abstract interface class ChatRepository {
  /// Newest first; [before] (the last row's `lastMessageAt`, ISO) loads the next page.
  Future<List<ChatConversation>> conversations({String? before});

  /// Incoming message requests (not yet accepted), newest first.
  Future<List<ChatConversation>> requests();

  /// How many incoming requests are waiting.
  Future<int> requestCount();

  Future<void> acceptRequest(String conversationId);

  Future<void> declineRequest(String conversationId);

  /// Blocks the other member from inside the thread (also declines a pending request and hides it).
  Future<void> blockFromChat(String conversationId);

  Future<void> unblockFromChat(String conversationId);

  /// One conversation (with the other person's online state), for a chat
  /// opened from a notification or link.
  Future<ChatConversation> conversation(String id);

  /// Gets or creates the conversation with [otherUserId] (`direct` = any active
  /// member; `student_connect` needs an accepted connection).
  Future<ChatConversation> start(String otherUserId, {String contextType = 'direct'});

  /// Oldest first. [beforeId] pages back from that message (compared as time + id on the server, so equal
  /// timestamps are never skipped); [afterId] returns what came after it, for catching up after a reconnect.
  /// [before] (ISO time) is the older, less exact cursor.
  Future<List<ChatMessage>> messages(String conversationId, {String? before, String? beforeId, String? afterId, int? limit});

  /// [reelId] sends that reel as a card and [attachment] a photo (text may
  /// then be empty). A retry with the same [clientId] returns the stored
  /// message instead of posting twice.
  Future<ChatMessage> send(String conversationId, String text, {String? reelId, ChatAttachment? attachment, String? clientId});

  Future<ChatMessage> edit(String conversationId, String messageId, String text);

  Future<ChatMessage> delete(String conversationId, String messageId);

  /// Forwards [messageId] to up to 5 conversations at once; each target succeeds or fails independently.
  Future<List<ForwardResult>> forward(String messageId, List<String> conversationIds);

  /// Uploads a photo for a message and returns its `/uploads/...` path.
  Future<String> uploadPhoto(List<int> bytes, String filename, {String subtype = 'jpeg'});

  /// Uploads a video or document (private storage) and returns the attachment to pass to [send].
  /// Give a [path] to stream from disk (phones) or [bytes] (web).
  Future<ChatAttachment> uploadChatFile({
    String? path,
    List<int>? bytes,
    required String filename,
    required String mime,
    void Function(int sent, int total)? onProgress,
  });

  /// A fresh link for a message's video/document: the one delivered with the message expires after a few hours.
  Future<String> attachmentUrl(String messageId);

  /// Members matching [query] (name or username), excluding the user.
  Future<List<ChatContact>> searchMembers(String query);

  /// People the user might want to message (shared communities first).
  Future<List<ChatContact>> suggestions({int limit = 12});

  Future<void> markRead(String conversationId);

  /// Silences push for one conversation (this user only).
  Future<void> setMuted(String conversationId, {required bool muted});

  /// "Delete for me": hides the conversation until a newer message arrives.
  Future<void> hideConversation(String conversationId);

  /// Reports a message received in a conversation (`reason` is a backend REPORT_REASONS value).
  Future<void> reportMessage(String messageId, String reason, {String? details});

  Future<int> unreadCount();

  /// `GET /chat/config`: whether the server has chat switched on (CHAT_ENABLED). Public; always answers.
  Future<bool> isEnabled();

  Future<void> registerDevice(String token, String platform);

  Future<void> unregisterDevice(String token);
}

class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl(this._dio);

  final Dio _dio;

  static const _base = '/chat';

  static String _id(String id) => Uri.encodeComponent(id);

  @override
  Future<List<ChatConversation>> conversations({String? before}) => guardApi(() async {
        final res = await _dio.get<Object?>(
          '$_base/conversations',
          queryParameters: {'limit': chatInboxPageSize, 'before': ?before},
        );
        return parseList(res.data, ChatConversation.fromJson);
      });

  @override
  Future<List<ChatConversation>> requests() => guardApi(() async {
        final res = await _dio.get<Object?>(
          '$_base/conversations',
          queryParameters: {'limit': chatInboxPageSize, 'box': 'requests'},
        );
        return parseList(res.data, ChatConversation.fromJson);
      });

  @override
  Future<int> requestCount() => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/unread-count');
        return (jsonObject(res.data)['requestCount'] as num?)?.toInt() ?? 0;
      });

  @override
  Future<void> acceptRequest(String conversationId) =>
      guardApi(() => _dio.post<Object?>('$_base/conversations/${_id(conversationId)}/accept'));

  @override
  Future<void> declineRequest(String conversationId) =>
      guardApi(() => _dio.post<Object?>('$_base/conversations/${_id(conversationId)}/decline'));

  @override
  Future<void> blockFromChat(String conversationId) =>
      guardApi(() => _dio.post<Object?>('$_base/conversations/${_id(conversationId)}/block'));

  @override
  Future<void> unblockFromChat(String conversationId) =>
      guardApi(() => _dio.delete<Object?>('$_base/conversations/${_id(conversationId)}/block'));

  @override
  Future<void> setMuted(String conversationId, {required bool muted}) => guardApi(
        () => _dio.put<Object?>('$_base/conversations/${_id(conversationId)}/mute', data: {'muted': muted}),
      );

  @override
  Future<void> hideConversation(String conversationId) =>
      guardApi(() => _dio.delete<Object?>('$_base/conversations/${_id(conversationId)}'));

  @override
  Future<void> reportMessage(String messageId, String reason, {String? details}) => guardApi(
        () => _dio.post<Object?>('/reports', data: {
          'targetType': 'CHAT_MESSAGE',
          'targetId': messageId,
          'reason': reason,
          if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
        }),
      );

  @override
  Future<ChatConversation> conversation(String id) => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/conversations/${_id(id)}');
        return ChatConversation.fromJson(jsonObject(res.data));
      });

  @override
  Future<ChatConversation> start(String otherUserId, {String contextType = 'direct'}) =>
      guardApi(() async {
        final res = await _dio.post<Object?>(
          '$_base/conversations',
          data: {'otherUserId': otherUserId, 'contextType': contextType},
        );
        return ChatConversation.fromJson(jsonObject(res.data));
      });

  @override
  Future<List<ChatMessage>> messages(String conversationId, {String? before, String? beforeId, String? afterId, int? limit}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(
          '$_base/conversations/${_id(conversationId)}/messages',
          queryParameters: {
            'limit': limit ?? chatPageSize,
            if (beforeId != null) 'beforeId': beforeId else 'before': ?before,
            'afterId': ?afterId,
          },
        );
        return parseList(res.data, ChatMessage.fromJson);
      });

  @override
  Future<ChatMessage> send(String conversationId, String text, {String? reelId, ChatAttachment? attachment, String? clientId}) =>
      guardApi(() async {
        final res = await _dio.post<Object?>(
          '$_base/conversations/${_id(conversationId)}/messages',
          data: {'text': text.trim(), 'reelId': ?reelId, 'attachment': ?attachment?.toJson(), 'clientId': ?clientId},
        );
        return ChatMessage.fromJson(jsonObject(res.data));
      });

  @override
  Future<ChatMessage> edit(String conversationId, String messageId, String text) => guardApi(() async {
        final res = await _dio.patch<Object?>(
          '$_base/conversations/${_id(conversationId)}/messages/${_id(messageId)}',
          data: {'text': text.trim()},
        );
        return ChatMessage.fromJson(jsonObject(res.data));
      });

  @override
  Future<ChatMessage> delete(String conversationId, String messageId) => guardApi(() async {
        final res = await _dio.delete<Object?>('$_base/conversations/${_id(conversationId)}/messages/${_id(messageId)}');
        return ChatMessage.fromJson(jsonObject(res.data));
      });

  @override
  Future<List<ForwardResult>> forward(String messageId, List<String> conversationIds) => guardApi(() async {
        final res = await _dio.post<Object?>(
          '$_base/messages/${_id(messageId)}/forward',
          data: {'conversationIds': conversationIds, 'clientId': _newClientId()},
        );
        return parseList(jsonObject(res.data)['results'], ForwardResult.fromJson);
      });

  @override
  Future<String> uploadPhoto(List<int> bytes, String filename, {String subtype = 'jpeg'}) => guardApi(() async {
        final form = FormData()
          ..fields.add(const MapEntry('folder', 'chat'))
          ..files.add(MapEntry(
            'file',
            MultipartFile.fromBytes(bytes, filename: filename, contentType: DioMediaType('image', subtype)),
          ));
        final res = await _dio.post<Object?>('/upload', data: form);
        return jsonObject(res.data)['path'] as String;
      });

  @override
  Future<ChatAttachment> uploadChatFile({
    String? path,
    List<int>? bytes,
    required String filename,
    required String mime,
    void Function(int sent, int total)? onProgress,
  }) =>
      guardApi(() async {
        final slash = mime.indexOf('/');
        final type = DioMediaType(mime.substring(0, slash), mime.substring(slash + 1));
        final file = path != null
            ? await MultipartFile.fromFile(path, filename: filename, contentType: type)
            : MultipartFile.fromBytes(bytes!, filename: filename, contentType: type);
        final res = await _dio.post<Object?>(
          '$_base/uploads',
          data: FormData()..files.add(MapEntry('file', file)),
          onSendProgress: onProgress,
          options: Options(sendTimeout: const Duration(minutes: 10), receiveTimeout: const Duration(minutes: 2)),
        );
        return ChatAttachment.fromJson(jsonObject(res.data));
      });

  @override
  Future<String> attachmentUrl(String messageId) => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/messages/${_id(messageId)}/attachment');
        return jsonObject(res.data)['url'] as String;
      });

  @override
  Future<List<ChatContact>> searchMembers(String query) => guardApi(() async {
        final res = await _dio.get<Object?>('/users/members', queryParameters: {'search': query, 'page': 1, 'limit': 20});
        return parseDataList(res.data, ChatContact.fromJson);
      });

  @override
  Future<List<ChatContact>> suggestions({int limit = 12}) => guardApi(() async {
        final res = await _dio.get<Object?>('/users/members/suggestions', queryParameters: {'limit': limit});
        return parseList(res.data, ChatContact.fromJson);
      });

  @override
  Future<void> markRead(String conversationId) => guardApi(() async {
        await _dio.post<Object?>('$_base/conversations/${_id(conversationId)}/read');
      });

  @override
  Future<bool> isEnabled() => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/config');
        return jsonObject(res.data)['enabled'] == true;
      });

  @override
  Future<int> unreadCount() => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/unread-count');
        return (jsonObject(res.data)['count'] as num?)?.toInt() ?? 0;
      });

  @override
  Future<void> registerDevice(String token, String platform) => guardApi(() async {
        await _dio.post<Object?>('$_base/devices', data: {'token': token, 'platform': platform});
      });

  @override
  Future<void> unregisterDevice(String token) => guardApi(() async {
        await _dio.delete<Object?>('$_base/devices', data: {'token': token});
      });
}

final chatRepositoryProvider = Provider<ChatRepository>((ref) => ChatRepositoryImpl(ref.watch(dioProvider)));

/// Whether chat (one-to-one and community group chat) is switched on server-side. Everything chat related
/// stays hidden until this is true (`chatEnabledProvider).value ?? false`), so an unreachable server hides it.
final chatEnabledProvider = FutureProvider<bool>((ref) => ref.watch(chatRepositoryProvider).isEnabled());
