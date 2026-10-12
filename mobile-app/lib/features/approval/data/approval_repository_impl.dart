import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_endpoints.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/utils/date_utils.dart';
import '../../community/data/models/community_dtos.dart';
import '../../community/domain/entities/community.dart';
import '../../feed/data/models/post_dtos.dart';
import '../../feed/domain/entities/post.dart';
import '../../listings/data/listings_repository_impl.dart';
import '../../listings/domain/listing.dart';
import '../domain/approval_repository.dart';

class ApprovalRepositoryImpl implements ApprovalRepository {
  ApprovalRepositoryImpl(this._dio);

  final Dio _dio;

  static const pageSize = 20;

  Map<String, Object> _page(int page) => {'page': page, 'limit': pageSize};

  @override
  Future<Paged<Post>> pendingPosts({int page = 1}) => guardApi(() async {
        final res = await _dio.get<Object?>(ApiEndpoints.pendingPosts, queryParameters: _page(page));
        return parsePaged(res.data, PostDto.fromJson).map((d) => d.toEntity());
      });

  @override
  Future<Paged<Community>> pendingCommunities({int page = 1}) => guardApi(() async {
        final res = await _dio.get<Object?>(ApiEndpoints.pendingCommunities, queryParameters: _page(page));
        return parsePaged(res.data, CommunityDto.fromJson).map((d) => d.toEntity());
      });

  @override
  Future<Paged<Listing>> pendingListings(ListingKind kind, {int page = 1}) => guardApi(() async {
        final res = await _dio.get<Object?>('/${kind.api}/pending', queryParameters: _page(page));
        return parsePaged(res.data, (j) => parseListing(kind, j));
      });

  @override
  Future<void> reviewPost(String id, ReviewAction action, {String? reason}) =>
      _review(ApiEndpoints.postReview(id, action.path), action, reason);

  @override
  Future<void> reviewCommunity(String id, ReviewAction action, {String? reason}) =>
      _review(ApiEndpoints.communityReview(id, action.path), action, reason);

  @override
  Future<void> reviewListing(ListingKind kind, String id, ReviewAction action, {String? reason}) =>
      _review('/${kind.api}/${Uri.encodeComponent(id)}/${action.path}', action, reason);

  Future<void> _review(String path, ReviewAction action, String? reason) => guardApi(() async {
        final text = reason?.trim() ?? '';
        await _dio.put<Object?>(
          path,
          data: action == ReviewAction.approve || text.isEmpty ? null : {'reason': text},
        );
      });

  @override
  Future<Paged<StudentQueueItem>> studentQueue({required bool mentors, int page = 1}) => guardApi(() async {
        final res = await _dio.get<Object?>(
          '/student-connect/verification-queue',
          queryParameters: {..._page(page), 'type': mentors ? 'mentor' : 'student'},
        );
        return parsePaged(res.data, _student);
      });

  @override
  Future<void> reviewStudent(String userId, {required bool mentor, required bool approve, String? reason}) =>
      guardApi(() async {
        final action = switch ((mentor, approve)) {
          (false, true) => 'approve',
          (false, false) => 'request-info',
          (true, true) => 'approve-mentor',
          (true, false) => 'reject-mentor',
        };
        await _dio.post<Object?>(
          '/student-connect/verification-queue/${Uri.encodeComponent(userId)}/$action',
          data: approve ? null : {'reason': reason?.trim() ?? ''},
        );
      });

  @override
  Future<Uint8List> verificationDocument(String userId) => guardApi(() async {
        final res = await _dio.get<List<int>>(
          '/student-connect/verification-document/${Uri.encodeComponent(userId)}',
          options: Options(responseType: ResponseType.bytes),
        );
        return Uint8List.fromList(res.data ?? const []);
      });

  static StudentQueueItem _student(Map<String, dynamic> j) {
    String? s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    List<String> list(Object? v) => v is List<dynamic> ? [for (final e in v) if (e is String) e] : const [];
    final doc = j['verificationDocument'];
    final year = j['yearOfStudy'];
    return StudentQueueItem(
      userId: '${j['userId']}',
      name: s(j['displayName']) ?? s(j['firstName']) ?? 'Student',
      email: s(j['email']),
      avatar: s(j['avatar']) ?? s(j['photoUrl']),
      university: s(j['universityName']) ?? s(j['universityFreeText']),
      course: s(j['course']),
      studyLevel: s(j['studyLevel']),
      yearOfStudy: year == null ? null : '$year',
      country: s(j['countryName']),
      city: s(j['cityName']),
      shortIntro: s(j['shortIntro']),
      mentorBio: s(j['mentorBio']),
      guidanceAreas: list(j['guidanceAreas']),
      languages: list(j['languages']),
      needsInfo: j['status'] == 'NEEDS_INFO',
      reason: s(j['lastRejectionReason']),
      documentName: doc is Map<String, dynamic> ? s(doc['name']) : null,
      documentMime: doc is Map<String, dynamic> ? s(doc['mimeType']) : null,
      createdAt: parseServerDate(s(j['createdAt'])),
    );
  }
}

final approvalRepositoryProvider = Provider<ApprovalRepository>((ref) {
  return ApprovalRepositoryImpl(ref.watch(dioProvider));
});
