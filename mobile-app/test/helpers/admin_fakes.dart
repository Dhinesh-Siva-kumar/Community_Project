import 'package:dio/dio.dart';
import 'package:tamilya/core/network/json_utils.dart';
import 'package:tamilya/features/admin_tools/data/admin_reports_repository.dart';
import 'package:tamilya/features/reels/data/admin_reels_repository.dart';
import 'package:tamilya/features/reels/domain/reel.dart';

Reel testReel(String id, {String status = 'PENDING', bool featured = false, String caption = 'Kolam at dawn'}) => Reel.fromJson({
      'id': id,
      'caption': caption,
      'hashtags': ['kolam'],
      'visibility': 'PUBLIC',
      'status': status,
      'videoUrl': null,
      'coverUrl': null,
      'durationMs': 12000,
      'isFeatured': featured,
      'counts': {'likes': 3, 'comments': 1, 'saves': 0, 'views': 40, 'shares': 2},
      'user': {'id': 'u9', 'userName': 'anbu', 'displayName': 'Anbu Selvan'},
      'createdAt': '2026-11-14T10:00:00.000Z',
    });

/// In-memory admin Reels API.
class FakeAdminReelsRepository extends AdminReelsRepository {
  FakeAdminReelsRepository() : super(Dio());

  final calls = <String>[];
  var reels = <AdminReel>[
    AdminReel(reel: testReel('r1'), pendingReports: 2),
    AdminReel(reel: testReel('r2', status: 'APPROVED', caption: 'Pongal song')),
  ];
  var trackList = <AdminTrack>[
    const AdminTrack(track: ReelTrack(id: 't1', title: 'Morning', artist: 'Band', url: '/uploads/reel-tracks/t1.mp3')),
  ];
  var cats = <AdminReelCategory>[
    const AdminReelCategory(id: 1, name: 'Dance', sortOrder: 0, reelCount: 4),
    const AdminReelCategory(id: 2, name: 'Food', sortOrder: 1),
  ];

  Reel _set(String id, String status, {bool? featured}) {
    final old = reels.firstWhere((r) => r.reel.id == id);
    final updated = testReel(id, status: status, featured: featured ?? old.reel.isFeatured, caption: old.reel.caption);
    reels = [for (final r in reels) r.reel.id == id ? r.withReel(updated) : r];
    return updated;
  }

  @override
  Future<Paged<AdminReel>> list(AdminReelQuery query, {int page = 1}) async {
    final q = query.toQuery(page);
    final items = reels.where((r) {
      if (q['featured'] == 'true') return r.reel.isFeatured;
      if (q['reported'] == 'true') return r.pendingReports > 0;
      final s = q['status'];
      return s == null || r.reel.status.name.toUpperCase() == s;
    }).toList();
    return Paged(items: items);
  }

  @override
  Future<AdminReelStats> stats() async => const AdminReelStats(byStatus: {'PENDING': 1, 'APPROVED': 1}, pendingReports: 2);

  @override
  Future<int> pendingCount() async => reels.where((r) => r.reel.status == ReelStatus.pending).length;

  @override
  Future<Reel> approve(String id) async {
    calls.add('approve:$id');
    return _set(id, 'APPROVED');
  }

  @override
  Future<Reel> reject(String id, {String? reason}) async {
    calls.add('reject:$id:$reason');
    return _set(id, 'REJECTED');
  }

  @override
  Future<Reel> hide(String id, {String? reason}) async {
    calls.add('hide:$id:$reason');
    return _set(id, 'HIDDEN');
  }

  @override
  Future<Reel> unhide(String id) async => _set(id, 'APPROVED');

  @override
  Future<Reel> setFeatured(String id, bool featured) async {
    calls.add('feature:$id:$featured');
    return _set(id, reels.firstWhere((r) => r.reel.id == id).reel.status.name.toUpperCase(), featured: featured);
  }

  @override
  Future<void> remove(String id, {String? reason}) async {
    calls.add('remove:$id:$reason');
    reels = reels.where((r) => r.reel.id != id).toList();
  }

  @override
  Future<List<AdminTrack>> tracks() async => trackList;

  @override
  Future<AdminTrack> updateTrack(
    String id, {
    String? title,
    String? artist,
    String? mood,
    String? credit,
    bool? isActive,
    String? source,
    ReelTrackLicenceType? licenceType,
  }) async {
    calls.add('track:$id:${isActive ?? title}');
    final old = trackList.firstWhere((t) => t.track.id == id);
    final next = AdminTrack(track: old.track, isActive: isActive ?? old.isActive);
    trackList = [for (final t in trackList) t.track.id == id ? next : t];
    return next;
  }

  @override
  Future<void> removeTrack(String id) async {
    calls.add('removeTrack:$id');
    trackList = trackList.where((t) => t.track.id != id).toList();
  }

  @override
  Future<List<AdminReelCategory>> categories() async => cats;

  @override
  Future<AdminReelCategory> createCategory(String name) async {
    calls.add('addCategory:$name');
    final c = AdminReelCategory(id: cats.length + 1, name: name, sortOrder: cats.length);
    cats = [...cats, c];
    return c;
  }

  @override
  Future<AdminReelCategory> updateCategory(int id, {String? name, bool? isActive, int? sortOrder}) async {
    calls.add('category:$id:${name ?? isActive ?? sortOrder}');
    final old = cats.firstWhere((c) => c.id == id);
    final next = old.copyWith(name: name, isActive: isActive, sortOrder: sortOrder);
    cats = [for (final c in cats) c.id == id ? next : c]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return next;
  }
}

/// In-memory admin Reports API.
class FakeAdminReportsRepository extends AdminReportsRepository {
  FakeAdminReportsRepository() : super(Dio());

  final calls = <String>[];
  var reports = <AdminReport>[
    const AdminReport(
      id: 'p1',
      targetType: 'USER',
      targetId: 'u2',
      targetLabel: 'Priya S',
      reason: 'HARASSMENT',
      status: 'PENDING',
      details: 'Rude messages',
      reporterName: 'Kavi',
    ),
    const AdminReport(id: 'p2', targetType: 'REEL', targetId: 'r1', targetLabel: 'Kolam at dawn', reason: 'COPYRIGHT', status: 'PENDING'),
  ];

  @override
  Future<Paged<AdminReport>> list(AdminReportQuery q, {int page = 1}) async => Paged(
        items: reports
            .where((r) => (q.status == null || r.status == q.status) && (q.targetType == null || r.targetType == q.targetType))
            .toList(),
      );

  @override
  Future<int> pendingCount() async => reports.where((r) => r.isPending).length;

  @override
  Future<void> resolve(String id, {required bool reviewed, String? note, bool blockUser = false}) async {
    calls.add('resolve:$id:${reviewed ? 'REVIEWED' : 'DISMISSED'}:$note:$blockUser');
    reports = [
      for (final r in reports)
        r.id == id
            ? AdminReport(
                id: r.id,
                targetType: r.targetType,
                targetId: r.targetId,
                targetLabel: r.targetLabel,
                reason: r.reason,
                status: reviewed ? 'REVIEWED' : 'DISMISSED',
                adminNote: note,
              )
            : r,
    ];
  }
}
