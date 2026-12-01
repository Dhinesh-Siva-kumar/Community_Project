import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/utils/date_utils.dart';
import '../../chat/data/chat_repository.dart';

/// How many messages one page of a community chat holds.
const communityChatPageSize = 30;

/// The quoted message a reply points at.
class CommunityChatReply {
  const CommunityChatReply({
    required this.id,
    required this.senderId,
    this.senderName,
    this.text = '',
    this.attachmentType,
    this.deleted = false,
  });

  factory CommunityChatReply.fromJson(Map<String, dynamic> j) => CommunityChatReply(
        id: '${j['id']}',
        senderId: '${j['senderId']}',
        senderName: j['senderName'] as String?,
        text: (j['text'] as String?) ?? '',
        attachmentType: j['attachmentType'] as String?,
        deleted: j['deleted'] == true,
      );

  final String id, senderId, text;
  final String? senderName, attachmentType;
  final bool deleted;
}

class CommunityChatMessage {
  const CommunityChatMessage({
    required this.id,
    required this.communityId,
    required this.senderId,
    required this.text,
    this.senderName,
    this.senderAvatar,
    this.createdAt,
    this.replyTo,
    this.mentionIds = const [],
    this.mentionNames = const {},
    this.attachment,
    this.sharedReel,
    this.editedAt,
    this.deletedAt,
    this.deletedByModerator = false,
    this.seenCount = 0,
  });

  factory CommunityChatMessage.fromJson(Map<String, dynamic> j) {
    final sender = (j['sender'] as Map?)?.cast<String, dynamic>() ?? const {};
    final mentions = (j['mentions'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? const [];
    return CommunityChatMessage(
      id: '${j['id']}',
      communityId: '${j['communityId']}',
      senderId: '${j['senderId']}',
      senderName: sender['displayName'] as String?,
      senderAvatar: sender['avatar'] as String?,
      text: (j['text'] as String?) ?? '',
      createdAt: parseServerDate(j['createdAt'] as String?),
      replyTo: j['replyTo'] is Map ? CommunityChatReply.fromJson((j['replyTo'] as Map).cast<String, dynamic>()) : null,
      mentionIds: (j['mentionIds'] as List?)?.map((e) => '$e').toList() ?? const [],
      mentionNames: {for (final m in mentions) '${m['id']}': (m['displayName'] as String?) ?? ''},
      attachment: j['attachment'] is Map ? ChatAttachment.fromJson((j['attachment'] as Map).cast<String, dynamic>()) : null,
      sharedReel: j['sharedReel'] is Map ? SharedReelCard.fromJson((j['sharedReel'] as Map).cast<String, dynamic>()) : null,
      editedAt: parseServerDate(j['editedAt'] as String?),
      deletedAt: parseServerDate(j['deletedAt'] as String?),
      deletedByModerator: j['deletedByModerator'] == true,
      seenCount: (j['seenCount'] as num?)?.toInt() ?? 0,
    );
  }

  final String id, communityId, senderId, text;
  final String? senderName, senderAvatar;
  final DateTime? createdAt, editedAt, deletedAt;
  final CommunityChatReply? replyTo;
  final List<String> mentionIds;

  /// Member id -> display name, for highlighting @mentions in [text].
  final Map<String, String> mentionNames;
  final ChatAttachment? attachment;
  final SharedReelCard? sharedReel;
  final bool deletedByModerator;

  /// How many other members have read up to this message (matters for the sender's own messages).
  final int seenCount;

  bool get isDeleted => deletedAt != null;

  CommunityChatMessage copyWith({int? seenCount}) => CommunityChatMessage(
        id: id,
        communityId: communityId,
        senderId: senderId,
        text: text,
        senderName: senderName,
        senderAvatar: senderAvatar,
        createdAt: createdAt,
        replyTo: replyTo,
        mentionIds: mentionIds,
        mentionNames: mentionNames,
        attachment: attachment,
        sharedReel: sharedReel,
        editedAt: editedAt,
        deletedAt: deletedAt,
        deletedByModerator: deletedByModerator,
        seenCount: seenCount ?? this.seenCount,
      );
}

/// What this user may do in a community's chat (`GET .../state`).
class CommunityChatState {
  const CommunityChatState({
    required this.available,
    this.reason,
    this.chatEnabled = false,
    this.isModerator = false,
    this.muted = false,
    this.unread = 0,
    this.mentions = 0,
  });

  factory CommunityChatState.fromJson(Map<String, dynamic> j) => CommunityChatState(
        available: j['available'] == true,
        reason: j['reason'] as String?,
        chatEnabled: j['chatEnabled'] == true,
        isModerator: j['isModerator'] == true,
        muted: j['muted'] == true,
        unread: (j['unread'] as num?)?.toInt() ?? 0,
        mentions: (j['mentions'] as num?)?.toInt() ?? 0,
      );

  final bool available, chatEnabled, isModerator, muted;
  final String? reason;
  final int unread, mentions;

  /// The Chat entry shows to members while it works, and to a moderator while it is switched off (to turn it on).
  bool get visible => available || (reason == 'DISABLED' && isModerator);

  CommunityChatState copyWith({bool? chatEnabled, bool? available, String? reason, bool? muted, int? unread}) =>
      CommunityChatState(
        available: available ?? this.available,
        reason: reason ?? this.reason,
        chatEnabled: chatEnabled ?? this.chatEnabled,
        isModerator: isModerator,
        muted: muted ?? this.muted,
        unread: unread ?? this.unread,
        mentions: mentions,
      );
}

/// A community member shown in the @mention list or the seen-by list.
class CommunityChatMember {
  const CommunityChatMember({required this.id, required this.name, this.avatar, this.seenAt});

  factory CommunityChatMember.fromJson(Map<String, dynamic> j) => CommunityChatMember(
        id: '${j['id']}',
        name: (j['displayName'] as String?) ?? (j['userName'] as String?) ?? 'Member',
        avatar: j['avatar'] as String?,
        seenAt: parseServerDate(j['seenAt'] as String?),
      );

  final String id, name;
  final String? avatar;
  final DateTime? seenAt;
}

/// Community group chat REST API (`/api/community-chat`). Every method throws `ApiException`.
abstract interface class CommunityChatRepository {
  Future<CommunityChatState> state(String communityId);

  /// Oldest first. [beforeId] pages back; [afterId] returns what came after (reconnect catch-up).
  Future<List<CommunityChatMessage>> messages(String communityId, {String? beforeId, String? afterId, int? limit});

  /// A retry with the same [clientId] returns the stored message instead of posting twice.
  Future<CommunityChatMessage> send(
    String communityId,
    String text, {
    String? replyToId,
    List<String> mentionIds,
    ChatAttachment? attachment,
    String? clientId,
  });

  Future<CommunityChatMessage> edit(String communityId, String messageId, String text, {List<String> mentionIds});

  Future<CommunityChatMessage> delete(String communityId, String messageId);

  Future<void> markRead(String communityId);

  Future<List<CommunityChatMember>> seenBy(String communityId, String messageId);

  Future<List<CommunityChatMember>> mentionable(String communityId, String query);

  Future<void> setMuted(String communityId, {required bool muted});

  /// Owner / admin: switch the whole chat on or off.
  Future<void> setChatEnabled(String communityId, {required bool enabled});

  /// Owner / admin: remove a member from the chat (they stay in the community).
  Future<void> banMember(String communityId, String userId);

  Future<String> attachmentUrl(String messageId);

  Future<void> reportMessage(String messageId, String reason, {String? details});

  /// Total unread across communities (muted rooms excluded).
  Future<int> unreadCount();
}

class CommunityChatRepositoryImpl implements CommunityChatRepository {
  CommunityChatRepositoryImpl(this._dio);

  final Dio _dio;

  static const _base = '/community-chat';

  static String _id(String id) => Uri.encodeComponent(id);
  String _c(String id) => '$_base/communities/${_id(id)}';

  @override
  Future<CommunityChatState> state(String communityId) => guardApi(() async {
        final res = await _dio.get<Object?>('${_c(communityId)}/state');
        return CommunityChatState.fromJson(jsonObject(res.data));
      });

  @override
  Future<List<CommunityChatMessage>> messages(String communityId, {String? beforeId, String? afterId, int? limit}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(
          '${_c(communityId)}/messages',
          queryParameters: {'limit': limit ?? communityChatPageSize, 'beforeId': ?beforeId, 'afterId': ?afterId},
        );
        return parseList(res.data, CommunityChatMessage.fromJson);
      });

  @override
  Future<CommunityChatMessage> send(
    String communityId,
    String text, {
    String? replyToId,
    List<String> mentionIds = const [],
    ChatAttachment? attachment,
    String? clientId,
  }) =>
      guardApi(() async {
        final res = await _dio.post<Object?>('${_c(communityId)}/messages', data: {
          'text': text.trim(),
          'replyToId': ?replyToId,
          'mentionIds': mentionIds,
          'attachment': ?attachment?.toJson(),
          'clientId': ?clientId,
        });
        return CommunityChatMessage.fromJson(jsonObject(res.data));
      });

  @override
  Future<CommunityChatMessage> edit(String communityId, String messageId, String text, {List<String> mentionIds = const []}) =>
      guardApi(() async {
        final res = await _dio.patch<Object?>(
          '${_c(communityId)}/messages/${_id(messageId)}',
          data: {'text': text.trim(), 'mentionIds': mentionIds},
        );
        return CommunityChatMessage.fromJson(jsonObject(res.data));
      });

  @override
  Future<CommunityChatMessage> delete(String communityId, String messageId) => guardApi(() async {
        final res = await _dio.delete<Object?>('${_c(communityId)}/messages/${_id(messageId)}');
        return CommunityChatMessage.fromJson(jsonObject(res.data));
      });

  @override
  Future<void> markRead(String communityId) => guardApi(() async {
        await _dio.post<Object?>('${_c(communityId)}/read');
      });

  @override
  Future<List<CommunityChatMember>> seenBy(String communityId, String messageId) => guardApi(() async {
        final res = await _dio.get<Object?>('${_c(communityId)}/messages/${_id(messageId)}/seen');
        return parseList(res.data, CommunityChatMember.fromJson);
      });

  @override
  Future<List<CommunityChatMember>> mentionable(String communityId, String query) => guardApi(() async {
        final res = await _dio.get<Object?>('${_c(communityId)}/mentionable', queryParameters: {'q': query, 'limit': 8});
        return parseList(res.data, CommunityChatMember.fromJson);
      });

  @override
  Future<void> setMuted(String communityId, {required bool muted}) =>
      guardApi(() => _dio.put<Object?>('${_c(communityId)}/mute', data: {'muted': muted}));

  @override
  Future<void> setChatEnabled(String communityId, {required bool enabled}) =>
      guardApi(() => _dio.put<Object?>('${_c(communityId)}/settings', data: {'chatEnabled': enabled}));

  @override
  Future<void> banMember(String communityId, String userId) =>
      guardApi(() => _dio.post<Object?>('${_c(communityId)}/members/${_id(userId)}/chat-ban'));

  @override
  Future<String> attachmentUrl(String messageId) => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/messages/${_id(messageId)}/attachment');
        return jsonObject(res.data)['url'] as String;
      });

  @override
  Future<void> reportMessage(String messageId, String reason, {String? details}) => guardApi(
        () => _dio.post<Object?>('/reports', data: {
          'targetType': 'COMMUNITY_CHAT_MESSAGE',
          'targetId': messageId,
          'reason': reason,
          if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
        }),
      );

  @override
  Future<int> unreadCount() => guardApi(() async => parseCount((await _dio.get<Object?>('$_base/unread-count')).data));
}

final communityChatRepositoryProvider =
    Provider<CommunityChatRepository>((ref) => CommunityChatRepositoryImpl(ref.watch(dioProvider)));
