import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../domain/reel.dart';

/// HTTP wrapper over `/api/reels` (same endpoints as the web `ReelService`).
/// Every call throws `ApiException` on failure.
class ReelsRepository {
  ReelsRepository(this._dio);

  final Dio _dio;

  static String _e(String id) => Uri.encodeComponent(id);

  /// `{ data, nextCursor }` → a page of reels.
  static ReelSlice<Reel> _cursorPage(Object? body) {
    final json = jsonObject(body);
    return ReelSlice(parseList(json['data'], Reel.fromJson), json['nextCursor'] as String?);
  }

  /// `{ data, page, totalPages }` → a page whose "cursor" is the next page number.
  static ReelSlice<Reel> _offsetPage(Object? body) {
    final paged = parsePaged(body, Reel.fromJson);
    return ReelSlice(paged.items, paged.hasMore ? '${paged.page + 1}' : null);
  }

  Future<ReelConfig> config() => guardApi(() async {
        final res = await _dio.get<Object?>('/reels/config');
        return ReelConfig.fromJson(jsonObject(res.data));
      });

  Future<ReelSlice<Reel>> feed(ReelFeedTab tab, {String? cursor, int limit = 8}) => guardApi(() async {
        final res = await _dio.get<Object?>('/reels/feed', queryParameters: {
          'tab': tab.api,
          'limit': limit,
          'cursor': ?cursor,
        });
        return _cursorPage(res.data);
      });

  Future<ReelExplore> explore() => guardApi(() async {
        final json = jsonObject((await _dio.get<Object?>('/reels/explore')).data);
        return ReelExplore(
          categories: parseList(json['categories'], ReelCategory.fromJson),
          trending: parseList(json['trending'], Reel.fromJson),
          featured: parseList(json['featured'], Reel.fromJson),
          hashtags: [
            for (final h in (json['hashtags'] as List?) ?? const [])
              if (h is Map) ReelHashtag('${h['tag']}', (h['reelCount'] as num?)?.toInt() ?? 0),
          ],
        );
      });

  /// Keyword (caption / member) or `#hashtag` search, optionally in a category.
  Future<ReelSlice<Reel>> search({String? query, String? hashtag, int? categoryId, String? userId, String? cursor}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>('/reels/search', queryParameters: {
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
          'hashtag': ?hashtag,
          'categoryId': ?categoryId,
          'userId': ?userId,
          'cursor': ?cursor,
        });
        return _cursorPage(res.data);
      });

  Future<Reel> reel(String id) => guardApi(() async {
        return Reel.fromJson(jsonObject((await _dio.get<Object?>('/reels/${_e(id)}')).data));
      });

  /// The signed-in member's own reels, any status.
  Future<ReelSlice<Reel>> mine({String? page}) => guardApi(() async {
        final res = await _dio.get<Object?>('/reels/me', queryParameters: {'page': page ?? '1', 'limit': 24});
        return _offsetPage(res.data);
      });

  Future<ReelSlice<Reel>> saved({String? page}) => guardApi(() async {
        final res = await _dio.get<Object?>('/reels/me/saved', queryParameters: {'page': page ?? '1', 'limit': 24});
        return _offsetPage(res.data);
      });

  /// Returns the new like count.
  Future<int> like(String id) => _likeCount(_dio.post<Object?>('/reels/${_e(id)}/like'));
  Future<int> unlike(String id) => _likeCount(_dio.delete<Object?>('/reels/${_e(id)}/like'));

  Future<void> save(String id) => guardApi(() => _dio.post<Object?>('/reels/${_e(id)}/save'));
  Future<void> unsave(String id) => guardApi(() => _dio.delete<Object?>('/reels/${_e(id)}/save'));

  Future<ReelSlice<ReelComment>> comments(String id, {String? cursor}) => guardApi(() async {
        final res = await _dio.get<Object?>('/reels/${_e(id)}/comments', queryParameters: {'limit': 20, 'cursor': ?cursor});
        final json = jsonObject(res.data);
        return ReelSlice(parseList(json['data'], ReelComment.fromJson), json['nextCursor'] as String?);
      });

  Future<ReelComment> addComment(String id, String content) => guardApi(() async {
        final res = await _dio.post<Object?>('/reels/${_e(id)}/comments', data: {'content': content});
        return ReelComment.fromJson(jsonObject(res.data));
      });

  Future<void> deleteComment(String commentId) =>
      guardApi(() => _dio.delete<Object?>('/reels/comments/${_e(commentId)}'));

  /// Counts a view once the reel was watched long enough (server de-duplicates).
  Future<void> recordView(String id, {required int watchMs, required bool completed}) => guardApi(
        () => _dio.post<Object?>('/reels/${_e(id)}/view', data: {'watchMs': watchMs, 'completed': completed}),
      );

  /// Returns the new share count.
  Future<int> recordShare(String id) => guardApi(() async {
        final json = jsonObject((await _dio.post<Object?>('/reels/${_e(id)}/share')).data);
        return (json['shareCount'] as num?)?.toInt() ?? 0;
      });

  Future<void> report(String id, ReelReportReason reason, {String? details}) => guardApi(
        () => _dio.post<Object?>('/reports', data: {
          'targetType': 'REEL',
          'targetId': id,
          'reason': reason.api,
          if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
        }),
      );

  // ── Creating ────────────────────────────────────────────────────────────

  /// Active tracks of the licensed music library.
  Future<List<ReelTrack>> tracks() => guardApi(() async {
        return parseList((await _dio.get<Object?>('/reels/tracks')).data, ReelTrack.fromJson);
      });

  /// Active categories, in the admin's order.
  Future<List<ReelCategory>> categories() => guardApi(() async {
        return parseList((await _dio.get<Object?>('/reels/categories')).data, ReelCategory.fromJson);
      });

  /// Uploads the source video with the edit decisions *and* the publish
  /// details in one request. Answers 202 with the reel in PROCESSING; the
  /// server cuts, mixes and transcodes it, then auto-publishes it — there is
  /// no draft resting state for a new upload.
  Future<Reel> upload(
    ReelSource source,
    ReelEdit edit,
    ReelDetails details, {
    void Function(int sent, int total)? onProgress,
    CancelToken? cancelToken,
  }) =>
      guardApi(() async {
        final type = DioMediaType('video', source.subtype);
        final file = source.path != null
            ? await MultipartFile.fromFile(source.path!, filename: source.name, contentType: type)
            : MultipartFile.fromBytes(source.bytes!, filename: source.name, contentType: type);
        final form = FormData()
          ..fields.addAll(edit.toFields().entries)
          ..fields.addAll(details.toFields())
          ..files.add(MapEntry('video', file));
        final res = await _dio.post<Object?>(
          '/reels/uploads',
          data: form,
          onSendProgress: onProgress,
          cancelToken: cancelToken,
          // Large files on slow mobile networks.
          options: Options(sendTimeout: const Duration(minutes: 15), receiveTimeout: const Duration(minutes: 2)),
        );
        return Reel.fromJson(jsonObject(res.data));
      });

  Future<Reel> updateDetails(String id, ReelDetails details) => guardApi(() async {
        return Reel.fromJson(jsonObject((await _dio.patch<Object?>('/reels/${_e(id)}', data: details.toJson())).data));
      });

  /// Publishes (or, while still processing, publishes as soon as it is ready).
  Future<Reel> publish(String id) => guardApi(() async {
        final res = await _dio.post<Object?>('/reels/${_e(id)}/publish', data: {'rightsConfirmed': true});
        return Reel.fromJson(jsonObject(res.data));
      });

  /// Runs processing again for a FAILED reel.
  Future<Reel> retry(String id) => guardApi(() async {
        return Reel.fromJson(jsonObject((await _dio.post<Object?>('/reels/${_e(id)}/retry')).data));
      });

  Future<void> delete(String id) => guardApi(() => _dio.delete<Object?>('/reels/${_e(id)}'));

  static Future<int> _likeCount(Future<Response<Object?>> request) => guardApi(() async {
        final count = jsonObject((await request).data)['likeCount'];
        return (count as num?)?.toInt() ?? 0;
      });
}

final reelsRepositoryProvider = Provider<ReelsRepository>((ref) => ReelsRepository(ref.watch(dioProvider)));

/// The picked video: a file path on phones (streamed, never read into memory)
/// or the bytes on the web.
class ReelSource {
  const ReelSource({required this.name, required this.size, this.path, this.bytes})
      : assert(path != null || bytes != null);

  final String name;
  final int size;
  final String? path;
  final List<int>? bytes;

  /// `mp4`, `quicktime` (.mov) or `webm` — the types the server accepts.
  String get subtype => switch (name.split('.').last.toLowerCase()) {
        'mov' || 'qt' => 'quicktime',
        'webm' => 'webm',
        _ => 'mp4',
      };

  static const acceptedExtensions = {'mp4', 'm4v', 'mov', 'qt', 'webm'};

  bool get isAccepted => acceptedExtensions.contains(name.split('.').last.toLowerCase());
}
