import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/utils/date_utils.dart';

/// Tick state of a message the user sent.
enum MessageStatus { sent, delivered, read }

class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.otherUserId,
    required this.otherName,
    this.otherAvatar,
    this.lastMessage,
    this.lastMessageAt,
    this.unread = 0,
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
    );
  }

  final String id, otherUserId, otherName;
  final String? otherAvatar, lastMessage;
  final DateTime? lastMessageAt;
  final int unread;

  ChatConversation copyWith({String? lastMessage, DateTime? lastMessageAt, int? unread}) => ChatConversation(
        id: id,
        otherUserId: otherUserId,
        otherName: otherName,
        otherAvatar: otherAvatar,
        lastMessage: lastMessage ?? this.lastMessage,
        lastMessageAt: lastMessageAt ?? this.lastMessageAt,
        unread: unread ?? this.unread,
      );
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
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: '${j['id']}',
        conversationId: '${j['conversationId']}',
        senderId: '${j['senderId']}',
        text: (j['text'] as String?) ?? '',
        createdAt: parseServerDate(j['createdAt'] as String?),
        deliveredAt: parseServerDate(j['deliveredAt'] as String?),
        readAt: parseServerDate(j['readAt'] as String?),
      );

  final String id, conversationId, senderId, text;
  final DateTime? createdAt, deliveredAt, readAt;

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
      );
}

/// One-to-one chat REST API (`/api/chat`). Every method throws `ApiException`.
abstract interface class ChatRepository {
  Future<List<ChatConversation>> conversations();

  /// Gets or creates the conversation with [otherUserId] (`direct` = any active
  /// member; `student_connect` needs an accepted connection).
  Future<ChatConversation> start(String otherUserId, {String contextType = 'direct'});

  /// Oldest first; [before] (ISO time) pages back.
  Future<List<ChatMessage>> messages(String conversationId, {String? before});

  Future<ChatMessage> send(String conversationId, String text);

  Future<void> markRead(String conversationId);

  Future<int> unreadCount();

  Future<void> registerDevice(String token, String platform);

  Future<void> unregisterDevice(String token);
}

class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl(this._dio);

  final Dio _dio;

  static const _base = '/chat';

  static String _id(String id) => Uri.encodeComponent(id);

  @override
  Future<List<ChatConversation>> conversations() => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/conversations');
        return parseList(res.data, ChatConversation.fromJson);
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
  Future<List<ChatMessage>> messages(String conversationId, {String? before}) => guardApi(() async {
        final res = await _dio.get<Object?>(
          '$_base/conversations/${_id(conversationId)}/messages',
          queryParameters: {'limit': 30, 'before': ?before},
        );
        return parseList(res.data, ChatMessage.fromJson);
      });

  @override
  Future<ChatMessage> send(String conversationId, String text) => guardApi(() async {
        final res = await _dio.post<Object?>(
          '$_base/conversations/${_id(conversationId)}/messages',
          data: {'text': text.trim()},
        );
        return ChatMessage.fromJson(jsonObject(res.data));
      });

  @override
  Future<void> markRead(String conversationId) => guardApi(() async {
        await _dio.post<Object?>('$_base/conversations/${_id(conversationId)}/read');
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
