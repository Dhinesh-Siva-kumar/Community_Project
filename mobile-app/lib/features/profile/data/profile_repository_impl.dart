import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/utils/date_utils.dart';
import '../../community/domain/entities/community.dart';
import '../../feed/data/models/post_dtos.dart';
import '../../feed/domain/entities/post.dart';
import '../domain/profile.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<UserProfile> getProfile() => guardApi(() async {
        final res = await _dio.get<Object?>('/users/profile');
        return parseProfile(jsonObject(res.data));
      });

  @override
  Future<UserProfile> updateProfile(ProfileUpdate update, {PickedImage? avatar}) =>
      guardApi(() async {
        // A photo goes up as multipart on its own: list fields (interests) don't survive
        // multipart parsing, so every other field is sent as JSON afterwards.
        if (avatar != null) {
          final form = FormData()
            ..files.add(MapEntry(
              'avatar',
              MultipartFile.fromBytes(
                avatar.bytes,
                filename: avatar.name,
                contentType: DioMediaType('image', avatar.subtype),
              ),
            ));
          final res = await _dio.put<Object?>('/users/profile', data: form);
          final fields = update.toFields();
          if (fields.isEmpty) return parseProfile(jsonObject(res.data));
        }
        final res = await _dio.put<Object?>('/users/profile', data: update.toFields());
        return parseProfile(jsonObject(res.data));
      });

  @override
  Future<void> changePassword({required String currentPassword, required String newPassword}) =>
      guardApi(() async {
        await _dio.put<Object?>('/users/password', data: {'currentPassword': currentPassword, 'newPassword': newPassword});
      });

  @override
  Future<void> setChatAllowed(bool value) => guardApi(() async {
        await _dio.put<Object?>('/users/chat-settings', data: {'chatAllowed': value});
      });

  @override
  Future<void> setShowPresence(bool value) => guardApi(() async {
        await _dio.put<Object?>('/users/chat-settings', data: {'showPresence': value});
      });

  @override
  Future<Paged<Post>> savedPosts({int page = 1}) => guardApi(() async {
        final res = await _dio.get<Object?>('/posts/saved', queryParameters: {'page': page, 'limit': 10});
        return parsePaged(res.data, PostDto.fromJson).map((d) => d.toEntity());
      });

  @override
  Future<NotificationPreferences> getPreferences() => guardApi(() async {
        final res = await _dio.get<Object?>('/notifications/preferences');
        return _prefs(jsonObject(res.data));
      });

  @override
  Future<NotificationPreferences> setPreferences(NotificationPreferences prefs) => guardApi(() async {
        final res = await _dio.put<Object?>(
          '/notifications/preferences',
          data: {
            'mutedTypes': prefs.mutedTypes.toList()..sort(),
            'emailDigestEnabled': prefs.emailDigestEnabled,
          },
        );
        return _prefs(jsonObject(res.data));
      });

  @override
  Future<void> deleteAccount() => guardApi(() async {
        await _dio.delete<Object?>('/users/me', data: {'confirm': 'DELETE'});
      });

  @override
  Future<List<BlockedMember>> blockedMembers() => guardApi(() async {
        final res = await _dio.get<Object?>('/users/blocks');
        final list = res.data is List<dynamic> ? res.data as List<dynamic> : const <dynamic>[];
        return [
          for (final item in list.whereType<Map<String, dynamic>>())
            BlockedMember(
              id: item['id'] as String,
              userName: _s(item['userName']) ?? '',
              displayName: _s(item['displayName']) ?? _s(item['userName']) ?? '',
              avatar: _s(item['avatar']),
            ),
        ];
      });

  @override
  Future<void> blockMember(String userId) => guardApi(() async {
        await _dio.post<Object?>('/users/blocks/${Uri.encodeComponent(userId)}');
      });

  @override
  Future<void> unblockMember(String userId) => guardApi(() async {
        await _dio.delete<Object?>('/users/blocks/${Uri.encodeComponent(userId)}');
      });

  static NotificationPreferences _prefs(Map<String, dynamic> j) {
    final muted = j['mutedTypes'];
    return NotificationPreferences(
      mutedTypes: {if (muted is List<dynamic>) ...muted.whereType<String>()},
      emailDigestEnabled: j['emailDigestEnabled'] == true,
    );
  }
}

String? _s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

UserProfile parseProfile(Map<String, dynamic> j) {
  final completion = j['profileCompletion'];
  final communities = j['communities'];
  final countryId = j['countryId'];
  return UserProfile(
    id: j['id'] as String,
    userName: j['userName'] as String? ?? '',
    displayName: j['displayName'] as String? ?? '',
    role: j['role'] as String? ?? 'USER',
    email: _s(j['email']),
    phoneNo: _s(j['phoneNo']),
    whatsappNo: _s(j['whatsappNo']),
    avatar: _s(j['avatar']),
    countryId: countryId is num ? countryId.toInt() : null,
    country: _s(j['country']),
    state: _s(j['state']),
    location: _s(j['location']),
    pincode: _s(j['pincode']),
    bio: _s(j['bio']),
    occupation: _s(j['occupation']),
    company: _s(j['company']),
    website: _s(j['website']),
    linkedinUrl: _s(j['linkedinUrl']),
    stateId: (j['stateId'] as num?)?.toInt(),
    cityId: (j['cityId'] as num?)?.toInt(),
    city: _s(j['city']),
    interests: [for (final i in (j['interests'] as List<dynamic>?) ?? const []) if (i is String && i.isNotEmpty) i],
    professionalCategory: _s(j['professionalCategory']),
    occupationType: _s(j['occupationType']),
    institution: _s(j['institution']),
    course: _s(j['course']),
    graduationYear: (j['graduationYear'] as num?)?.toInt(),
    isTrusted: j['isTrusted'] == true,
    chatAllowed: j['chatAllowed'] != false,
    showPresence: j['showPresence'] != false,
    profileCompletion: completion is num ? completion.toInt().clamp(0, 100) : 0,
    communityCount: communities is List<dynamic> ? communities.length : 0,
    createdAt: parseServerDate(_s(j['createdAt'])),
  );
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepositoryImpl(ref.watch(dioProvider));
});
