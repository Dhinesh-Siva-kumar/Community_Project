import 'package:dio/dio.dart';

import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/json_utils.dart';
import '../models/post_dtos.dart';

/// HTTP wrapper over the backend posts endpoints. Throws `ApiException`.
class FeedRemoteDataSource {
  FeedRemoteDataSource(this._dio);

  final Dio _dio;

  Future<List<PostDto>> joinedPosts({required int limit}) => guardApi(() async {
        final res = await _dio.get<Object?>(
          ApiEndpoints.posts,
          // Only ever send `joined=true`: the backend coerces any non-empty
          // string (including "false") to true.
          queryParameters: {'joined': 'true', 'limit': limit},
        );
        return parseDataList(res.data, PostDto.fromJson);
      });

  /// One author's approved posts (`GET /posts?userId=`); [mediaOnly] keeps posts with a photo or video.
  Future<List<PostDto>> memberPosts(String userId, {bool mediaOnly = false, int page = 1, int limit = 18}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(
          ApiEndpoints.posts,
          queryParameters: {'userId': userId, if (mediaOnly) 'hasMedia': 'true', 'page': page, 'limit': limit},
        );
        return parseDataList(res.data, PostDto.fromJson);
      });

  Future<PostDto> post(String postId) => guardApi(() async {
        final res = await _dio.get<Object?>(ApiEndpoints.post(postId));
        return PostDto.fromJson(jsonObject(res.data));
      });

  Future<void> deletePost(String postId) => guardApi(() async {
        await _dio.delete<Object?>(ApiEndpoints.post(postId));
      });

  Future<int> like(String postId) => _likeCount(_dio.post<Object?>(ApiEndpoints.postLike(postId)));

  Future<int> unlike(String postId) =>
      _likeCount(_dio.delete<Object?>(ApiEndpoints.postLike(postId)));

  Future<void> save(String postId) => guardApi(() async {
        await _dio.post<Object?>(ApiEndpoints.postSave(postId));
      });

  Future<void> unsave(String postId) => guardApi(() async {
        await _dio.delete<Object?>(ApiEndpoints.postSave(postId));
      });

  Future<List<CommentDto>> comments(String postId, {required int page, required int limit}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(
          ApiEndpoints.postComments(postId),
          queryParameters: {'page': page, 'limit': limit},
        );
        return parseDataList(res.data, CommentDto.fromJson);
      });

  Future<CommentDto> addComment(String postId, String content) => guardApi(() async {
        final res = await _dio.post<Object?>(
          ApiEndpoints.postComments(postId),
          data: {'content': content},
        );
        return CommentDto.fromJson(jsonObject(res.data));
      });

  Future<void> reportPost(String postId, String? reason) => guardApi(() async {
        await _dio.post<Object?>('/reports', data: {
          'targetType': 'POST',
          'targetId': postId,
          // `reason` is an enum on the server; the post sheet collects free text,
          // so it is sent as OTHER with that text as the (required) details.
          'reason': 'OTHER',
          if (reason != null && reason.trim().isNotEmpty) 'details': reason.trim(),
        });
      });

  Future<void> deleteComment(String commentId) => guardApi(() async {
        await _dio.delete<Object?>('/posts/comments/${Uri.encodeComponent(commentId)}');
      });

  /// Like/unlike answer `{ message, likeCount }`.
  static Future<int> _likeCount(Future<Response<Object?>> request) => guardApi(() async {
        final count = jsonObject((await request).data)['likeCount'];
        return (count as num).toInt();
      });
}
