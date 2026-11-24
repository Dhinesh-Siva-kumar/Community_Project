import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';

/// A member's public card (`GET /api/users/members/:id`).
class Member {
  const Member({
    required this.id,
    required this.displayName,
    required this.userName,
    this.avatar,
    this.occupation,
    this.place,
    this.joinedAt,
    this.chatAllowed = true,
    this.isPrivate = false,
    this.followStatus = 'NONE',
    this.followsYou = false,
    this.followersCount = 0,
    this.followingCount = 0,
  });

  factory Member.fromJson(Map<String, dynamic> j) {
    String? s(Object? v) => v is String && v.isNotEmpty ? v : null;
    final stats = j['stats'] is Map<String, dynamic> ? j['stats'] as Map<String, dynamic> : const <String, dynamic>{};
    return Member(
      id: '${j['id']}',
      displayName: s(j['displayName']) ?? s(j['userName']) ?? '',
      userName: s(j['userName']) ?? '',
      avatar: s(j['avatar']),
      occupation: s(j['occupation']),
      place: [s(j['city']), s(j['state']), s(j['country'])].whereType<String>().join(', '),
      joinedAt: DateTime.tryParse('${j['joinedAt']}'),
      chatAllowed: j['chatAllowed'] != false,
      isPrivate: j['isPrivate'] == true,
      followStatus: s(j['followStatus']) ?? 'NONE',
      followsYou: j['followsYou'] == true,
      followersCount: (stats['followers'] as num?)?.toInt() ?? 0,
      followingCount: (stats['following'] as num?)?.toInt() ?? 0,
    );
  }

  final String id, displayName, userName;
  final String? avatar, occupation, place;
  final DateTime? joinedAt;
  final bool chatAllowed;
  final bool isPrivate;
  /// 'NONE' | 'PENDING' | 'ACCEPTED'
  final String followStatus;
  final bool followsYou;
  final int followersCount, followingCount;

  bool get isFollowing => followStatus == 'ACCEPTED';

  Member copyWith({String? followStatus, int? followersCount, int? followingCount}) => Member(
        id: id, displayName: displayName, userName: userName, avatar: avatar, occupation: occupation,
        place: place, joinedAt: joinedAt, chatAllowed: chatAllowed, isPrivate: isPrivate, followsYou: followsYou,
        followStatus: followStatus ?? this.followStatus,
        followersCount: followersCount ?? this.followersCount,
        followingCount: followingCount ?? this.followingCount,
      );
}

abstract interface class MembersRepository {
  /// Throws `ApiException` (404 when the member is inactive, blocked or missing).
  Future<Member> member(String id);
}

class MembersRepositoryImpl implements MembersRepository {
  MembersRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<Member> member(String id) => guardApi(() async {
        final res = await _dio.get<Object?>('/users/members/${Uri.encodeComponent(id)}');
        return Member.fromJson(jsonObject(res.data));
      });
}

final membersRepositoryProvider = Provider<MembersRepository>((ref) => MembersRepositoryImpl(ref.watch(dioProvider)));

final memberProvider = FutureProvider.autoDispose.family<Member, String>(
  (ref, id) => ref.watch(membersRepositoryProvider).member(id),
);
