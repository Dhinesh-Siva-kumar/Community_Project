import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';

/// A row in a Followers / Following / Requests list.
class FollowListItem {
  const FollowListItem({
    required this.id,
    required this.userName,
    required this.displayName,
    this.avatar,
    this.isFollowing = false,
  });

  factory FollowListItem.fromJson(Map<String, dynamic> j) {
    String? s(Object? v) => v is String && v.isNotEmpty ? v : null;
    return FollowListItem(
      id: '${j['id']}',
      userName: s(j['userName']) ?? '',
      displayName: s(j['displayName']) ?? s(j['userName']) ?? '',
      avatar: s(j['avatar']),
      isFollowing: j['isFollowing'] == true,
    );
  }

  final String id, userName, displayName;
  final String? avatar;
  final bool isFollowing;

  FollowListItem copyWith({bool? isFollowing}) =>
      FollowListItem(id: id, userName: userName, displayName: displayName, avatar: avatar, isFollowing: isFollowing ?? this.isFollowing);
}

/// Result of a follow/unfollow/accept action: the new status + updated counts.
class FollowActionResult {
  const FollowActionResult({required this.followStatus, required this.followers, required this.following});

  factory FollowActionResult.fromJson(Map<String, dynamic> j) => FollowActionResult(
        followStatus: '${j['followStatus'] ?? 'NONE'}',
        followers: (j['followers'] as num?)?.toInt() ?? 0,
        following: (j['following'] as num?)?.toInt() ?? 0,
      );

  final String followStatus;
  final int followers, following;
}

/// Follow/unfollow between members. Every method throws `ApiException`.
abstract interface class FollowRepository {
  Future<FollowActionResult> follow(String userId);

  /// Also cancels my own pending request to this user — same action, same direction.
  Future<FollowActionResult> unfollow(String userId);

  /// Owner removes someone who follows them — the opposite direction from unfollow.
  Future<void> removeFollower(String userId);

  Future<Paged<FollowListItem>> followers(String userId, {int page = 1, String? search});
  Future<Paged<FollowListItem>> following(String userId, {int page = 1, String? search});
  Future<Paged<FollowListItem>> requests({int page = 1});

  Future<FollowActionResult> acceptRequest(String userId);
  Future<void> rejectRequest(String userId);

  Future<bool> setPrivateAccount(bool isPrivate);
}

class FollowRepositoryImpl implements FollowRepository {
  FollowRepositoryImpl(this._dio);

  final Dio _dio;

  static String _id(String id) => '/users/members/${Uri.encodeComponent(id)}';

  @override
  Future<FollowActionResult> follow(String userId) => guardApi(() async {
        final res = await _dio.post<Object?>('${_id(userId)}/follow');
        return FollowActionResult.fromJson(jsonObject(res.data));
      });

  @override
  Future<FollowActionResult> unfollow(String userId) => guardApi(() async {
        final res = await _dio.delete<Object?>('${_id(userId)}/follow');
        return FollowActionResult.fromJson(jsonObject(res.data));
      });

  @override
  Future<void> removeFollower(String userId) => guardApi(() async {
        await _dio.delete<Object?>('/users/followers/${Uri.encodeComponent(userId)}');
      });

  @override
  Future<Paged<FollowListItem>> followers(String userId, {int page = 1, String? search}) => guardApi(() async {
        final res = await _dio.get<Object?>('${_id(userId)}/followers', queryParameters: {
          'page': page, 'limit': 20, if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        });
        return parsePaged(res.data, FollowListItem.fromJson);
      });

  @override
  Future<Paged<FollowListItem>> following(String userId, {int page = 1, String? search}) => guardApi(() async {
        final res = await _dio.get<Object?>('${_id(userId)}/following', queryParameters: {
          'page': page, 'limit': 20, if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        });
        return parsePaged(res.data, FollowListItem.fromJson);
      });

  @override
  Future<Paged<FollowListItem>> requests({int page = 1}) => guardApi(() async {
        final res = await _dio.get<Object?>('/users/follow-requests', queryParameters: {'page': page, 'limit': 20});
        return parsePaged(res.data, FollowListItem.fromJson);
      });

  @override
  Future<FollowActionResult> acceptRequest(String userId) => guardApi(() async {
        final res = await _dio.post<Object?>('/users/follow-requests/${Uri.encodeComponent(userId)}/accept');
        return FollowActionResult.fromJson(jsonObject(res.data));
      });

  @override
  Future<void> rejectRequest(String userId) => guardApi(() async {
        await _dio.post<Object?>('/users/follow-requests/${Uri.encodeComponent(userId)}/reject');
      });

  @override
  Future<bool> setPrivateAccount(bool isPrivate) => guardApi(() async {
        final res = await _dio.put<Object?>('/users/privacy', data: {'isPrivate': isPrivate});
        return jsonObject(res.data)['isPrivate'] == true;
      });
}

final followRepositoryProvider = Provider<FollowRepository>((ref) => FollowRepositoryImpl(ref.watch(dioProvider)));
