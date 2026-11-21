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
  });

  factory Member.fromJson(Map<String, dynamic> j) {
    String? s(Object? v) => v is String && v.isNotEmpty ? v : null;
    return Member(
      id: '${j['id']}',
      displayName: s(j['displayName']) ?? s(j['userName']) ?? '',
      userName: s(j['userName']) ?? '',
      avatar: s(j['avatar']),
      occupation: s(j['occupation']),
      place: [s(j['city']), s(j['state']), s(j['country'])].whereType<String>().join(', '),
      joinedAt: DateTime.tryParse('${j['joinedAt']}'),
      chatAllowed: j['chatAllowed'] != false,
    );
  }

  final String id, displayName, userName;
  final String? avatar, occupation, place;
  final DateTime? joinedAt;
  final bool chatAllowed;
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
