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
    this.bio,
    this.company,
    this.website,
    this.linkedinUrl,
    this.institution,
    this.course,
    this.interests = const [],
    this.isTrusted = false,
  });

  factory Member.fromJson(Map<String, dynamic> j) {
    String? s(Object? v) => v is String && v.isNotEmpty ? v : null;
    final stats = j['stats'] is Map<String, dynamic>
        ? j['stats'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return Member(
      id: '${j['id']}',
      displayName: s(j['displayName']) ?? s(j['userName']) ?? '',
      userName: s(j['userName']) ?? '',
      avatar: s(j['avatar']),
      occupation: s(j['occupation']),
      place: [
        s(j['city']),
        s(j['state']),
        s(j['country']),
      ].whereType<String>().join(', '),
      joinedAt: DateTime.tryParse('${j['joinedAt']}'),
      chatAllowed: j['chatAllowed'] != false,
      isPrivate: j['isPrivate'] == true,
      followStatus: s(j['followStatus']) ?? 'NONE',
      followsYou: j['followsYou'] == true,
      followersCount: (stats['followers'] as num?)?.toInt() ?? 0,
      followingCount: (stats['following'] as num?)?.toInt() ?? 0,
      bio: s(j['bio']),
      company: s(j['company']),
      website: s(j['website']),
      linkedinUrl: s(j['linkedinUrl']),
      institution: s(j['institution']),
      course: s(j['course']),
      interests: [
        for (final i in (j['interests'] as List?) ?? const [])
          if (i is String && i.isNotEmpty) i,
      ],
      isTrusted: j['isTrusted'] == true,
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
  final String? bio, company, website, linkedinUrl, institution, course;
  final List<String> interests;
  final bool isTrusted;

  /// Whether the About tab has anything to show.
  bool get hasAbout =>
      bio != null ||
      company != null ||
      website != null ||
      linkedinUrl != null ||
      institution != null ||
      course != null ||
      interests.isNotEmpty;

  bool get isFollowing => followStatus == 'ACCEPTED';

  Member copyWith({
    String? followStatus,
    int? followersCount,
    int? followingCount,
  }) => Member(
    id: id,
    displayName: displayName,
    userName: userName,
    avatar: avatar,
    occupation: occupation,
    place: place,
    joinedAt: joinedAt,
    chatAllowed: chatAllowed,
    isPrivate: isPrivate,
    followsYou: followsYou,
    followStatus: followStatus ?? this.followStatus,
    followersCount: followersCount ?? this.followersCount,
    followingCount: followingCount ?? this.followingCount,
    bio: bio,
    company: company,
    website: website,
    linkedinUrl: linkedinUrl,
    institution: institution,
    course: course,
    interests: interests,
    isTrusted: isTrusted,
  );
}

/// A community a member belongs to (`GET /users/members/:id/communities`).
class MemberCommunity {
  const MemberCommunity({
    required this.id,
    required this.name,
    this.description,
    this.image,
    this.isPrivate = false,
  });

  factory MemberCommunity.fromJson(Map<String, dynamic> j) => MemberCommunity(
    id: '${j['id']}',
    name: '${j['name'] ?? ''}',
    description:
        j['description'] is String && (j['description'] as String).isNotEmpty
        ? j['description'] as String
        : null,
    image: j['image'] is String && (j['image'] as String).isNotEmpty
        ? j['image'] as String
        : null,
    isPrivate: j['isPrivate'] == true,
  );

  final String id, name;
  final String? description, image;
  final bool isPrivate;
}

/// One row of a member's recent activity (`GET /users/members/:id/activity`).
class MemberActivity {
  const MemberActivity({
    required this.type,
    required this.id,
    required this.text,
    this.postId,
    this.communityId,
    this.communityName,
    this.createdAt,
  });

  factory MemberActivity.fromJson(Map<String, dynamic> j) => MemberActivity(
    type: '${j['type']}',
    id: '${j['id']}',
    text: '${j['text'] ?? ''}',
    postId: j['postId'] == null ? null : '${j['postId']}',
    communityId: j['communityId'] == null ? null : '${j['communityId']}',
    communityName: j['communityName'] == null ? null : '${j['communityName']}',
    createdAt: DateTime.tryParse('${j['createdAt']}'),
  );

  /// `POST`, `COMMENT` or `JOINED`.
  final String type;
  final String id, text;
  final String? postId, communityId, communityName;
  final DateTime? createdAt;
}

abstract interface class MembersRepository {
  /// Throws `ApiException` (404 when the member is inactive, blocked or missing).
  Future<Member> member(String id);

  /// Communities the viewer is allowed to see for this member (private ones are filtered server-side).
  Future<List<MemberCommunity>> communities(
    String id, {
    int page = 1,
    int limit = 20,
  });

  Future<({List<MemberActivity> items, bool hasMore})> activity(
    String id, {
    int page = 1,
    int limit = 20,
  });
}

class MembersRepositoryImpl implements MembersRepository {
  MembersRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<Member> member(String id) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '/users/members/${Uri.encodeComponent(id)}',
    );
    return Member.fromJson(jsonObject(res.data));
  });

  @override
  Future<List<MemberCommunity>> communities(
    String id, {
    int page = 1,
    int limit = 20,
  }) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '/users/members/${Uri.encodeComponent(id)}/communities',
      queryParameters: {'page': page, 'limit': limit},
    );
    return parseDataList(res.data, MemberCommunity.fromJson);
  });

  @override
  Future<({List<MemberActivity> items, bool hasMore})> activity(
    String id, {
    int page = 1,
    int limit = 20,
  }) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '/users/members/${Uri.encodeComponent(id)}/activity',
      queryParameters: {'page': page, 'limit': limit},
    );
    final items = parseDataList(res.data, MemberActivity.fromJson);
    final body = res.data is Map<String, dynamic>
        ? res.data as Map<String, dynamic>
        : const <String, dynamic>{};
    return (items: items, hasMore: body['hasMore'] == true);
  });
}

final membersRepositoryProvider = Provider<MembersRepository>(
  (ref) => MembersRepositoryImpl(ref.watch(dioProvider)),
);

final memberProvider = FutureProvider.autoDispose.family<Member, String>(
  (ref, id) => ref.watch(membersRepositoryProvider).member(id),
);
