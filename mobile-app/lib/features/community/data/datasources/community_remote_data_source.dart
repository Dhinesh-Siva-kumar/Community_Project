import 'package:dio/dio.dart';

import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/json_utils.dart';
import '../../../feed/data/models/post_dtos.dart';
import '../../domain/entities/community.dart';
import '../models/community_dtos.dart';

/// HTTP wrapper for communities and community posts. Throws `ApiException`.
class CommunityRemoteDataSource {
  CommunityRemoteDataSource(this._dio);

  final Dio _dio;

  static const pageSize = 10;

  Future<Paged<CommunityDto>> list({
    required int page,
    String? search,
    required bool joinedOnly,
    Map<String, String> filters = const {},
  }) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(
          ApiEndpoints.communities,
          queryParameters: {
            'page': page,
            'limit': pageSize,
            if (search != null && search.isNotEmpty) 'search': search,
            // Never send joined=false: the backend coerces it to true.
            if (joinedOnly) 'joined': 'true',
            ...filters,
          },
        );
        return parsePaged(res.data, CommunityDto.fromJson);
      });

  Future<Paged<CommunityDto>> created({required int page}) => guardApi(() async {
        final res = await _dio.get<Object?>(
          '/communities/created',
          queryParameters: {'page': page, 'limit': pageSize},
        );
        return parsePaged(res.data, CommunityDto.fromJson);
      });

  Future<CommunityDto> saveCommunity(Map<String, Object?> body, {String? id}) => guardApi(() async {
        final res = id == null
            ? await _dio.post<Object?>(ApiEndpoints.communities, data: body)
            : await _dio.put<Object?>(ApiEndpoints.community(id), data: body);
        return CommunityDto.fromJson(jsonObject(res.data));
      });

  Future<void> deleteCommunity(String id) => guardApi(() async {
        await _dio.delete<Object?>(ApiEndpoints.community(id));
      });

  Future<CommunityDto> community(String id) => guardApi(() async {
        final res = await _dio.get<Object?>(ApiEndpoints.community(id));
        return CommunityDto.fromJson(jsonObject(res.data));
      });

  Future<Paged<MemberDto>> members(String id, {required int page}) => guardApi(() async {
        final res = await _dio.get<Object?>(
          ApiEndpoints.communityMembers(id),
          queryParameters: {'page': page, 'limit': 20},
        );
        return parsePaged(res.data, MemberDto.fromJson);
      });

  Future<void> join(String id) => guardApi(() async {
        await _dio.post<Object?>(ApiEndpoints.communityJoin(id));
      });

  Future<void> leave(String id) => guardApi(() async {
        await _dio.post<Object?>(ApiEndpoints.communityLeave(id));
      });

  Future<Paged<PostDto>> posts(String? communityId, {required int page, bool mine = false, String? status}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(
          mine ? ApiEndpoints.myPosts : ApiEndpoints.posts,
          queryParameters: {'communityId': ?communityId, 'page': page, 'limit': pageSize, 'status': ?status},
        );
        return parsePaged(res.data, PostDto.fromJson);
      });

  /// JSON when there are no images, multipart (`images` file fields) otherwise.
  Future<PostDto> createPost({
    required String communityId,
    required String content,
    required String type,
    required List<PickedImage> images,
    PickedVideo? video,
  }) =>
      guardApi(() async {
        final fields = {'content': content, 'type': type, 'communityId': communityId};
        final Object data = images.isEmpty && video == null ? fields : _form(fields, images: images, video: video);
        final res = await _dio.post<Object?>(ApiEndpoints.posts, data: data);
        return PostDto.fromJson(jsonObject(res.data));
      });

  /// JSON when nothing new is uploaded (so `images: []` can clear the
  /// gallery), multipart otherwise with each kept path as an `images` field.
  Future<PostDto> updatePost(
    String postId, {
    required String content,
    required String type,
    required List<String> keepImages,
    required List<PickedImage> newImages,
    required String? keepVideo,
    required PickedVideo? newVideo,
  }) =>
      guardApi(() async {
        final Object data;
        if (newImages.isEmpty && newVideo == null) {
          data = {'content': content, 'type': type, 'images': keepImages, 'video': keepVideo ?? ''};
        } else {
          data = _form(
            {'content': content, 'type': type, if (newVideo == null) 'video': keepVideo ?? ''},
            images: newImages,
            video: newVideo,
          )..fields.addAll([for (final p in keepImages) MapEntry('images', p)]);
        }
        final res = await _dio.put<Object?>(ApiEndpoints.post(postId), data: data);
        return PostDto.fromJson(jsonObject(res.data));
      });

  static FormData _form(Map<String, String> fields, {required List<PickedImage> images, PickedVideo? video}) =>
      FormData()
        ..fields.addAll(fields.entries)
        ..files.addAll([
          for (final img in images)
            MapEntry(
              'images',
              MultipartFile.fromBytes(img.bytes, filename: img.name, contentType: DioMediaType('image', img.subtype)),
            ),
          if (video != null)
            MapEntry(
              'video',
              MultipartFile.fromBytes(video.bytes, filename: video.name, contentType: DioMediaType('video', video.subtype)),
            ),
        ]);
}
