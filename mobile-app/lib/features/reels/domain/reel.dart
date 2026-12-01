import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/utils/date_utils.dart';

/// Reels: short vertical videos (backend `modules/reels`). Plain models with
/// hand-written `fromJson`, like the chat feature — no code generation.

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double? _doubleOrNull(Object? v) => v is num ? v.toDouble() : double.tryParse('$v');
Map<String, dynamic> _map(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};

/// `reels.status`. Others only ever see APPROVED + PUBLIC reels.
enum ReelStatus {
  processing,
  failed,
  draft,
  pending,
  approved,
  rejected,
  hidden;

  static ReelStatus fromApi(Object? value) =>
      ReelStatus.values.where((s) => s.name.toUpperCase() == '$value'.toUpperCase()).firstOrNull ?? approved;

  String get label => tr(switch (this) {
        processing => 'Processing',
        failed => 'Failed',
        draft => 'Draft',
        pending => 'Pending review',
        approved => 'Published',
        rejected => 'Not approved',
        hidden => 'Hidden by admin',
      });
}

/// Feed tabs — `GET /reels/feed?tab=`.
enum ReelFeedTab {
  forYou('forYou', 'For you'),
  trending('trending', 'Trending'),
  latest('latest', 'Latest');

  const ReelFeedTab(this.api, this.label);
  final String api;
  final String label;
}

class ReelUser {
  const ReelUser({
    required this.id,
    required this.userName,
    this.displayName,
    this.avatar,
    this.isTrusted = false,
    this.isAdmin = false,
    this.isPrivate = false,
    this.followStatus = 'NONE',
  });

  factory ReelUser.fromJson(Map<String, dynamic> j) => ReelUser(
        id: '${j['id']}',
        userName: (j['userName'] as String?) ?? '',
        displayName: j['displayName'] as String?,
        avatar: j['avatar'] as String?,
        isTrusted: j['isTrusted'] == true,
        isAdmin: j['isAdmin'] == true,
        isPrivate: j['isPrivate'] == true,
        followStatus: (j['followStatus'] as String?) ?? 'NONE',
      );

  final String id, userName;
  final String? displayName, avatar;
  final bool isTrusted;
  /// Admins/super admins can't be followed — the client hides the Follow button entirely.
  final bool isAdmin, isPrivate;
  /// 'NONE' | 'PENDING' | 'ACCEPTED'
  final String followStatus;

  String get name => (displayName?.trim().isNotEmpty ?? false) ? displayName!.trim() : userName;
  bool get isFollowing => followStatus == 'ACCEPTED';

  ReelUser copyWith({String? followStatus}) => ReelUser(
        id: id, userName: userName, displayName: displayName, avatar: avatar, isTrusted: isTrusted,
        isAdmin: isAdmin, isPrivate: isPrivate, followStatus: followStatus ?? this.followStatus,
      );
}

/// Background music mixed into the video (credit only — the audio is baked in).
class ReelMusic {
  const ReelMusic({required this.title, required this.artist, this.credit});

  final String title, artist;
  final String? credit;
}

class ReelCategory {
  const ReelCategory({required this.id, required this.name, this.reelCount = 0});

  factory ReelCategory.fromJson(Map<String, dynamic> j) =>
      ReelCategory(id: _int(j['id']), name: (j['name'] as String?) ?? '', reelCount: _int(j['reelCount']));

  final int id;
  final String name;
  final int reelCount;
}

class Reel {
  const Reel({
    required this.id,
    required this.user,
    this.caption = '',
    this.hashtags = const [],
    this.category,
    this.location,
    this.isPublic = true,
    this.status = ReelStatus.approved,
    this.rejectionReason,
    this.videoUrl,
    this.coverUrl,
    this.durationMs,
    this.width,
    this.height,
    this.aspectRatio,
    this.sourceWidth,
    this.sourceHeight,
    this.coverFocusX = 50,
    this.coverFocusY = 50,
    this.music,
    this.isFeatured = false,
    this.likes = 0,
    this.comments = 0,
    this.views = 0,
    this.shares = 0,
    this.isLiked = false,
    this.isSaved = false,
    this.isOwner = false,
    this.publishedAt,
    this.createdAt,
  });

  factory Reel.fromJson(Map<String, dynamic> j) {
    final counts = _map(j['counts']);
    final music = j['music'] is Map ? _map(j['music']) : null;
    final category = j['category'] is Map ? _map(j['category']) : null;
    return Reel(
      id: '${j['id']}',
      user: ReelUser.fromJson(_map(j['user'])),
      caption: (j['caption'] as String?) ?? '',
      hashtags: [for (final t in (j['hashtags'] as List?) ?? const []) '$t'],
      category: category == null ? null : ReelCategory.fromJson(category),
      location: j['location'] as String?,
      isPublic: j['visibility'] != 'PRIVATE',
      status: ReelStatus.fromApi(j['status']),
      rejectionReason: j['rejectionReason'] as String?,
      videoUrl: j['videoUrl'] as String?,
      coverUrl: j['coverUrl'] as String?,
      durationMs: j['durationMs'] == null ? null : _int(j['durationMs']),
      width: j['width'] == null ? null : _int(j['width']),
      height: j['height'] == null ? null : _int(j['height']),
      aspectRatio: _doubleOrNull(j['aspectRatio']),
      sourceWidth: j['sourceWidth'] == null ? null : _int(j['sourceWidth']),
      sourceHeight: j['sourceHeight'] == null ? null : _int(j['sourceHeight']),
      coverFocusX: j['coverFocusX'] == null ? 50 : _int(j['coverFocusX']),
      coverFocusY: j['coverFocusY'] == null ? 50 : _int(j['coverFocusY']),
      music: music == null
          ? null
          : ReelMusic(
              title: (music['title'] as String?) ?? '',
              artist: (music['artist'] as String?) ?? '',
              credit: music['credit'] as String?,
            ),
      isFeatured: j['isFeatured'] == true,
      likes: _int(counts['likes']),
      comments: _int(counts['comments']),
      views: _int(counts['views']),
      shares: _int(counts['shares']),
      isLiked: j['isLiked'] == true,
      isSaved: j['isSaved'] == true,
      isOwner: j['isOwner'] == true,
      publishedAt: parseServerDate(j['publishedAt'] as String?),
      createdAt: parseServerDate(j['createdAt'] as String?),
    );
  }

  final String id;
  final ReelUser user;
  final String caption;
  final List<String> hashtags;
  final ReelCategory? category;
  final String? location;
  final bool isPublic;
  final ReelStatus status;
  final String? rejectionReason;

  /// Null while processing, or for viewers who may not watch it.
  final String? videoUrl, coverUrl;
  final int? durationMs, width, height;
  /// width / height of the processed video; null when unknown. Decides cover
  /// vs. contain fit — see domain/reel_fit.dart.
  final double? aspectRatio;
  /// Pre-transcode source dimensions (owner/admin only).
  final int? sourceWidth, sourceHeight;
  /// Percentage (0-100) of the frame to keep centered when the player crops it (cover mode only).
  final int coverFocusX, coverFocusY;
  final ReelMusic? music;
  final bool isFeatured;
  final int likes, comments, views, shares;
  final bool isLiked, isSaved, isOwner;
  final DateTime? publishedAt, createdAt;

  /// Only published public reels can be liked, commented on or shared.
  bool get isLive => status == ReelStatus.approved && isPublic;

  Reel copyWith({bool? isLiked, bool? isSaved, int? likes, int? comments, int? shares, ReelUser? user}) => Reel(
        id: id,
        user: user ?? this.user,
        caption: caption,
        hashtags: hashtags,
        category: category,
        location: location,
        isPublic: isPublic,
        status: status,
        rejectionReason: rejectionReason,
        videoUrl: videoUrl,
        coverUrl: coverUrl,
        durationMs: durationMs,
        width: width,
        height: height,
        aspectRatio: aspectRatio,
        sourceWidth: sourceWidth,
        sourceHeight: sourceHeight,
        coverFocusX: coverFocusX,
        coverFocusY: coverFocusY,
        music: music,
        isFeatured: isFeatured,
        likes: likes ?? this.likes,
        comments: comments ?? this.comments,
        views: views,
        shares: shares ?? this.shares,
        isLiked: isLiked ?? this.isLiked,
        isSaved: isSaved ?? this.isSaved,
        isOwner: isOwner,
        publishedAt: publishedAt,
        createdAt: createdAt,
      );
}

class ReelComment {
  const ReelComment({required this.id, required this.content, required this.user, this.createdAt, this.canDelete = false});

  factory ReelComment.fromJson(Map<String, dynamic> j) => ReelComment(
        id: '${j['id']}',
        content: (j['content'] as String?) ?? '',
        user: ReelUser.fromJson(_map(j['user'])),
        createdAt: parseServerDate(j['createdAt'] as String?),
        canDelete: j['canDelete'] == true,
      );

  final String id, content;
  final ReelUser user;
  final DateTime? createdAt;
  final bool canDelete;
}

/// `GET /reels/config` — what the server allows.
class ReelConfig {
  const ReelConfig({
    this.enabled = false,
    this.uploadsEnabled = false,
    this.maxDurationSec = 90,
    this.maxUploadBytes = 100 * 1024 * 1024,
    this.captionMaxLength = 2200,
    this.commentMaxLength = 500,
    this.maxHashtags = 15,
    this.viewMinWatchMs = 3000,
  });

  factory ReelConfig.fromJson(Map<String, dynamic> j) {
    int read(String key, int fallback) => j[key] == null ? fallback : _int(j[key]);
    return ReelConfig(
      enabled: j['enabled'] == true,
      uploadsEnabled: j['uploadsEnabled'] == true,
      maxDurationSec: read('maxDurationSec', 90),
      maxUploadBytes: read('maxUploadBytes', 100 * 1024 * 1024),
      captionMaxLength: read('captionMaxLength', 2200),
      commentMaxLength: read('commentMaxLength', 500),
      maxHashtags: read('maxHashtags', 15),
      viewMinWatchMs: read('viewMinWatchMs', 3000),
    );
  }

  final bool enabled;

  /// False when publishing is switched off or the server can't process video.
  final bool uploadsEnabled;
  final int maxDurationSec, maxUploadBytes, captionMaxLength, commentMaxLength, maxHashtags;

  /// A view counts after this much watching (or when the reel finishes).
  final int viewMinWatchMs;
}

/// A licensed track from the admin music library (`GET /reels/tracks`).
class ReelTrack {
  const ReelTrack({required this.id, required this.title, required this.artist, required this.url, this.mood, this.credit, this.durationMs = 0});

  factory ReelTrack.fromJson(Map<String, dynamic> j) => ReelTrack(
        id: '${j['id']}',
        title: (j['title'] as String?) ?? '',
        artist: (j['artist'] as String?) ?? '',
        url: (j['url'] as String?) ?? '',
        mood: j['mood'] as String?,
        credit: j['credit'] as String?,
        durationMs: _int(j['durationMs']),
      );

  final String id, title, artist, url;
  final String? mood, credit;
  final int durationMs;
}

/// Edit decisions sent with the source video; the server does the cut and
/// the music mix (`UploadReelDto`).
class ReelEdit {
  const ReelEdit({
    required this.trimStartMs,
    required this.trimEndMs,
    required this.coverTimeMs,
    this.coverFocusX = 50,
    this.coverFocusY = 50,
    this.muted = false,
    this.trackId,
    this.trackStartMs = 0,
    this.originalVolume = 100,
    this.musicVolume = 70,
  });

  final int trimStartMs, trimEndMs, coverTimeMs, coverFocusX, coverFocusY, trackStartMs, originalVolume, musicVolume;
  final bool muted;
  final String? trackId;

  Map<String, String> toFields() => {
        'trimStartMs': '$trimStartMs',
        'trimEndMs': '$trimEndMs',
        'coverTimeMs': '$coverTimeMs',
        'coverFocusX': '$coverFocusX',
        'coverFocusY': '$coverFocusY',
        'muted': '$muted',
        if (trackId != null) ...{
          'trackId': trackId!,
          'trackStartMs': '$trackStartMs',
          'musicVolume': '$musicVolume',
        },
        'originalVolume': '$originalVolume',
      };
}

/// The publish details: sent with the source file on a new upload
/// (`POST /reels/uploads`), or alone when editing an existing reel
/// (`PATCH /reels/:id`).
class ReelDetails {
  const ReelDetails({this.caption = '', this.hashtags = const [], this.categoryId, this.location, this.isPublic = true});

  final String caption;
  final List<String> hashtags;
  final int? categoryId;
  final String? location;
  final bool isPublic;

  Map<String, Object?> toJson() => {
        'caption': caption.trim(),
        'hashtags': hashtags,
        'categoryId': categoryId,
        'location': (location?.trim().isEmpty ?? true) ? null : location!.trim(),
        'visibility': isPublic ? 'PUBLIC' : 'PRIVATE',
      };

  /// Same fields as [toJson], but as multipart form fields (repeated
  /// `hashtags[]` entries) for sending alongside the source video on upload.
  List<MapEntry<String, String>> toFields() {
    final loc = location?.trim();
    return [
      const MapEntry('rightsConfirmed', 'true'),
      MapEntry('caption', caption.trim()),
      MapEntry('visibility', isPublic ? 'PUBLIC' : 'PRIVATE'),
      if (categoryId != null) MapEntry('categoryId', '$categoryId'),
      if (loc != null && loc.isNotEmpty) MapEntry('location', loc),
      for (final tag in hashtags) MapEntry('hashtags[]', tag),
    ];
  }
}

/// Hashtag rule from the backend: letters (any script), digits, underscore.
final reelHashtagPattern = RegExp(r'^[\p{L}\p{M}\p{N}_]{1,50}$', unicode: true);

/// A cursor page (`{ data, nextCursor }`) or an offset page mapped onto one.
class ReelSlice<T> {
  const ReelSlice(this.items, this.next);

  final List<T> items;

  /// Cursor (or page number as text) for the next page; null at the end.
  final String? next;
}

class ReelHashtag {
  const ReelHashtag(this.tag, this.reelCount);

  final String tag;
  final int reelCount;
}

/// `GET /reels/explore`.
class ReelExplore {
  const ReelExplore({this.categories = const [], this.trending = const [], this.featured = const [], this.hashtags = const []});

  final List<ReelCategory> categories;
  final List<Reel> trending, featured;
  final List<ReelHashtag> hashtags;
}

/// Report reasons accepted by `POST /reports` (backend `REPORT_REASONS`).
enum ReelReportReason {
  spam('SPAM', 'Spam'),
  fakeScam('FAKE_SCAM', 'Fake or scam'),
  inappropriate('INAPPROPRIATE_CONTENT', 'Inappropriate content'),
  harassment('HARASSMENT', 'Harassment'),
  copyright('COPYRIGHT', 'Copyright'),
  other('OTHER', 'Something else');

  const ReelReportReason(this.api, this.label);
  final String api;
  final String label;
}
