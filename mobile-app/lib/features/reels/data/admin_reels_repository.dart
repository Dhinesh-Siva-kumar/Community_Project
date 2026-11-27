import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/utils/date_utils.dart';
import '../domain/reel.dart';

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

/// A reel in the admin list: the reel plus its open report count.
class AdminReel {
  const AdminReel({required this.reel, this.pendingReports = 0});

  factory AdminReel.fromJson(Map<String, dynamic> j) =>
      AdminReel(reel: Reel.fromJson(j), pendingReports: _int(j['pendingReports']));

  final Reel reel;
  final int pendingReports;

  AdminReel withReel(Reel r) => AdminReel(reel: r, pendingReports: pendingReports);
}

/// Headline numbers for the admin Reels page (`GET /reels/admin/stats`).
class AdminReelStats {
  const AdminReelStats({
    this.byStatus = const {},
    this.total = 0,
    this.views = 0,
    this.likes = 0,
    this.uploadsLast7Days = 0,
    this.pendingReports = 0,
    this.failuresLast7Days = 0,
    this.processingQueue = 0,
    this.ffmpegAvailable = true,
  });

  factory AdminReelStats.fromJson(Map<String, dynamic> j) {
    final totals = j['totals'] is Map ? (j['totals'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    final status = j['byStatus'] is Map ? (j['byStatus'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return AdminReelStats(
      byStatus: {for (final e in status.entries) e.key: _int(e.value)},
      total: _int(j['total']),
      views: _int(totals['views']),
      likes: _int(totals['likes']),
      uploadsLast7Days: _int(j['uploadsLast7Days']),
      pendingReports: _int(j['pendingReports']),
      failuresLast7Days: _int(j['processingFailuresLast7Days']),
      processingQueue: _int(j['processingQueue']),
      ffmpegAvailable: j['ffmpegAvailable'] != false,
    );
  }

  final Map<String, int> byStatus;
  final int total, views, likes, uploadsLast7Days, pendingReports, failuresLast7Days, processingQueue;
  final bool ffmpegAvailable;

  int count(String status) => byStatus[status] ?? 0;
}

/// Who added a track and when (admin view only).
class AdminTrackAddedBy {
  const AdminTrackAddedBy({required this.id, this.displayName});

  final String id;
  final String? displayName;
}

/// `reel_tracks.licence_type` — the terms a track may be used under.
enum ReelTrackLicenceType {
  original('ORIGINAL', 'Original recording'),
  royaltyFree('ROYALTY_FREE', 'Royalty-free'),
  ccBy('CC_BY', 'CC BY (attribution)'),
  purchased('PURCHASED', 'Purchased');

  const ReelTrackLicenceType(this.api, this.label);
  final String api;
  final String label;

  static ReelTrackLicenceType? fromApi(Object? value) =>
      value == null ? null : ReelTrackLicenceType.values.where((t) => t.api == value).firstOrNull;
}

/// A music library track as admins see it (with on/off state and licence info).
class AdminTrack {
  const AdminTrack({
    required this.track,
    this.isActive = true,
    this.createdAt,
    this.source,
    this.licenceType,
    this.addedBy,
    this.needsLicenceInfo = false,
  });

  factory AdminTrack.fromJson(Map<String, dynamic> j) {
    final addedByJson = j['addedBy'] is Map ? (j['addedBy'] as Map).cast<String, dynamic>() : null;
    return AdminTrack(
      track: ReelTrack.fromJson(j),
      isActive: j['isActive'] != false,
      createdAt: parseServerDate(j['createdAt'] as String?),
      source: j['source'] as String?,
      licenceType: ReelTrackLicenceType.fromApi(j['licenceType']),
      addedBy: addedByJson == null ? null : AdminTrackAddedBy(id: '${addedByJson['id']}', displayName: addedByJson['displayName'] as String?),
      needsLicenceInfo: j['needsLicenceInfo'] == true,
    );
  }

  final ReelTrack track;
  final bool isActive;
  final DateTime? createdAt;
  final String? source;
  final ReelTrackLicenceType? licenceType;
  final AdminTrackAddedBy? addedBy;
  final bool needsLicenceInfo;
}

/// A reel category as admins see it (inactive ones too).
class AdminReelCategory {
  const AdminReelCategory({
    required this.id,
    required this.name,
    this.isActive = true,
    this.sortOrder = 0,
    this.reelCount = 0,
  });

  factory AdminReelCategory.fromJson(Map<String, dynamic> j) => AdminReelCategory(
        id: _int(j['id']),
        name: (j['name'] as String?) ?? '',
        isActive: j['isActive'] != false,
        sortOrder: _int(j['sortOrder']),
        reelCount: _int(j['reelCount']),
      );

  final int id;
  final String name;
  final bool isActive;
  final int sortOrder, reelCount;

  AdminReelCategory copyWith({String? name, bool? isActive, int? sortOrder}) => AdminReelCategory(
        id: id,
        name: name ?? this.name,
        isActive: isActive ?? this.isActive,
        sortOrder: sortOrder ?? this.sortOrder,
        reelCount: reelCount,
      );
}

/// What the admin list shows (`GET /reels/admin` query).
class AdminReelQuery {
  const AdminReelQuery({this.status = 'PENDING', this.search = ''});

  /// A `reels.status` value, `FEATURED`, `REPORTED`, or null for all.
  final String? status;
  final String search;

  Map<String, Object> toQuery(int page) => {
        'page': page,
        'limit': 20,
        if (status == 'FEATURED') 'featured': 'true',
        if (status == 'REPORTED') 'reported': 'true',
        if (status != null && status != 'FEATURED' && status != 'REPORTED') 'status': status!,
        if (search.trim().isNotEmpty) 'search': search.trim(),
      };

  AdminReelQuery copyWith({String? status, bool clearStatus = false, String? search}) =>
      AdminReelQuery(status: clearStatus ? null : (status ?? this.status), search: search ?? this.search);
}

/// Admin side of Reels (`/api/reels/admin`, moderation, music, categories).
/// Every method throws `ApiException`.
class AdminReelsRepository {
  AdminReelsRepository(this._dio);

  final Dio _dio;

  static String _e(String id) => Uri.encodeComponent(id);

  Future<Paged<AdminReel>> list(AdminReelQuery query, {int page = 1}) => guardApi(() async {
        final res = await _dio.get<Object?>('/reels/admin', queryParameters: query.toQuery(page));
        return parsePaged(res.data, AdminReel.fromJson);
      });

  Future<AdminReelStats> stats() => guardApi(() async {
        return AdminReelStats.fromJson(jsonObject((await _dio.get<Object?>('/reels/admin/stats')).data));
      });

  Future<int> pendingCount() => guardApi(() async {
        final body = (await _dio.get<Object?>('/reels/pending-count')).data;
        return body is num ? body.toInt() : _int(jsonObject(body)['count']);
      });

  Future<Reel> approve(String id) => _moderate(id, 'approve');

  Future<Reel> reject(String id, {String? reason}) => _moderate(id, 'reject', {'reason': ?reason});

  Future<Reel> hide(String id, {String? reason}) => _moderate(id, 'hide', {'reason': ?reason});

  Future<Reel> unhide(String id) => _moderate(id, 'unhide');

  Future<Reel> setFeatured(String id, bool featured) => _moderate(id, 'feature', {'featured': featured});

  /// Soft-deletes the reel (the owner is told why when [reason] is given).
  Future<void> remove(String id, {String? reason}) =>
      guardApi(() => _dio.delete<Object?>('/reels/${_e(id)}', data: reason == null ? null : {'reason': reason}));

  Future<Reel> _moderate(String id, String action, [Map<String, Object>? body]) => guardApi(() async {
        final res = await _dio.put<Object?>('/reels/${_e(id)}/$action', data: body ?? const <String, Object>{});
        return Reel.fromJson(jsonObject(res.data));
      });

  // ── Music library ──

  Future<List<AdminTrack>> tracks() => guardApi(() async {
        return parseList((await _dio.get<Object?>('/reels/tracks', queryParameters: {'all': '1'})).data, AdminTrack.fromJson);
      });

  /// Uploads a licensed track (MP3, M4A, AAC, WAV or OGG, up to 25 MB).
  Future<AdminTrack> createTrack({
    required List<int> bytes,
    required String filename,
    required String title,
    required String artist,
    required String source,
    required ReelTrackLicenceType licenceType,
    String? mood,
    String? credit,
  }) =>
      guardApi(() async {
        final ext = filename.contains('.') ? filename.split('.').last.toLowerCase() : 'mp3';
        final subtype = switch (ext) { 'm4a' => 'mp4', 'aac' => 'aac', 'wav' => 'wav', 'ogg' => 'ogg', _ => 'mpeg' };
        final form = FormData()
          ..fields.addAll([
            MapEntry('title', title.trim()),
            MapEntry('artist', artist.trim()),
            MapEntry('source', source.trim()),
            MapEntry('licenceType', licenceType.api),
            if (mood != null && mood.trim().isNotEmpty) MapEntry('mood', mood.trim()),
            if (credit != null && credit.trim().isNotEmpty) MapEntry('credit', credit.trim()),
          ])
          ..files.add(MapEntry(
            'audio',
            MultipartFile.fromBytes(bytes, filename: filename, contentType: DioMediaType('audio', subtype)),
          ));
        final res = await _dio.post<Object?>(
          '/reels/tracks',
          data: form,
          options: Options(sendTimeout: const Duration(minutes: 5)),
        );
        return AdminTrack.fromJson(jsonObject(res.data));
      });

  Future<AdminTrack> updateTrack(
    String id, {
    String? title,
    String? artist,
    String? mood,
    String? credit,
    String? source,
    ReelTrackLicenceType? licenceType,
    bool? isActive,
  }) =>
      guardApi(() async {
        final res = await _dio.patch<Object?>('/reels/tracks/${_e(id)}', data: {
          'title': ?title,
          'artist': ?artist,
          'mood': ?mood,
          'credit': ?credit,
          'source': ?source,
          'licenceType': ?licenceType?.api,
          'isActive': ?isActive,
        });
        return AdminTrack.fromJson(jsonObject(res.data));
      });

  Future<void> removeTrack(String id) => guardApi(() => _dio.delete<Object?>('/reels/tracks/${_e(id)}'));

  // ── Categories ──

  Future<List<AdminReelCategory>> categories() => guardApi(() async {
        return parseList(
          (await _dio.get<Object?>('/reels/categories', queryParameters: {'all': 'true'})).data,
          AdminReelCategory.fromJson,
        );
      });

  Future<AdminReelCategory> createCategory(String name) => guardApi(() async {
        return AdminReelCategory.fromJson(jsonObject((await _dio.post<Object?>('/reels/categories', data: {'name': name.trim()})).data));
      });

  Future<AdminReelCategory> updateCategory(int id, {String? name, bool? isActive, int? sortOrder}) =>
      guardApi(() async {
        final res = await _dio.put<Object?>('/reels/categories/$id', data: {
          if (name != null) 'name': name.trim(),
          'isActive': ?isActive,
          'sortOrder': ?sortOrder,
        });
        return AdminReelCategory.fromJson(jsonObject(res.data));
      });
}

final adminReelsRepositoryProvider =
    Provider<AdminReelsRepository>((ref) => AdminReelsRepository(ref.watch(dioProvider)));
