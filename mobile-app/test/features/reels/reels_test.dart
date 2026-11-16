import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/core/network/api_exception.dart';
import 'package:tamilya/core/router/app_router.dart';
import 'package:tamilya/features/notifications/presentation/notification_display.dart';
import 'package:tamilya/features/reels/data/reels_repository.dart';
import 'package:tamilya/features/reels/domain/reel.dart';
import 'package:tamilya/features/reels/presentation/reels_providers.dart';
import 'package:tamilya/features/reels/presentation/widgets/reel_page.dart';

import '../../helpers/api_harness.dart';

/// `formatReel()` in backend reels.service.ts.
Map<String, dynamic> reelJson(String id, {bool liked = false, bool saved = false, int likes = 3, String status = 'APPROVED'}) => {
      'id': id,
      'caption': 'Pongal kolam',
      'hashtags': ['pongal', 'kolam'],
      'category': {'id': 2, 'name': 'Tamil Culture', 'slug': 'tamil-culture'},
      'location': null,
      'visibility': 'PUBLIC',
      'status': status,
      'rejectionReason': null,
      'videoUrl': '/uploads/reels/$id.mp4',
      'coverUrl': '/uploads/reels/$id.jpg',
      'durationMs': 12400,
      'width': 720,
      'height': 1280,
      'isMuted': false,
      'music': {'id': 't1', 'title': 'Morning', 'artist': 'Kevin MacLeod', 'credit': '"Morning" Kevin MacLeod (CC BY 4.0)'},
      'isFeatured': false,
      'counts': {'likes': likes, 'comments': 2, 'saves': 1, 'views': 1500, 'shares': 4},
      'isLiked': liked,
      'isSaved': saved,
      'isOwner': false,
      'user': {'id': 'u1', 'userName': 'kavi', 'displayName': 'Kavi', 'avatar': null, 'isTrusted': true},
      'publishedAt': '2026-11-14T08:00:00.000Z',
      'createdAt': '2026-11-14T07:55:00.000Z',
    };

void main() {
  setUpAll(() => registerFallbackValue(RequestOptions()));

  group('Reel.fromJson', () {
    test('reads the backend shape', () {
      final r = Reel.fromJson(reelJson('r1'));
      expect(r.user.name, 'Kavi');
      expect(r.user.isTrusted, isTrue);
      expect(r.hashtags, ['pongal', 'kolam']);
      expect(r.category?.name, 'Tamil Culture');
      expect(r.music?.artist, 'Kevin MacLeod');
      expect(r.music?.credit, contains('CC BY'));
      expect((r.likes, r.comments, r.views, r.shares), (3, 2, 1500, 4));
      expect(r.isLive, isTrue);
      // Parsed to local time; the moment is what matters.
      expect(r.publishedAt!.isAtSameMomentAs(DateTime.utc(2026, 11, 14, 8)), isTrue);
    });

    test('a pending or private reel is not live; missing name falls back to the username', () {
      final pending = Reel.fromJson({...reelJson('r2', status: 'PENDING'), 'user': {'id': 'u2', 'userName': 'mani'}});
      expect(pending.status, ReelStatus.pending);
      expect(pending.isLive, isFalse);
      expect(pending.user.name, 'mani');
      final private = Reel.fromJson({...reelJson('r3'), 'visibility': 'PRIVATE'});
      expect(private.isLive, isFalse);
    });

    test('compact counts', () {
      expect(compactCount(999), '999');
      expect(compactCount(1000), '1K');
      expect(compactCount(1250), '1.3K');
      expect(compactCount(25000), '25K');
      expect(compactCount(2500000), '2.5M');
    });
  });

  group('ReelsRepository', () {
    late ApiHarness api;
    late ReelsRepository repo;

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
      repo = ReelsRepository(api.dio);
    });

    test('feed sends the tab and cursor and returns the next cursor', () async {
      api.on('GET /reels/feed', [
        (200, {'data': [reelJson('r1'), reelJson('r2')], 'nextCursor': 'abc'}),
      ]);
      final page = await repo.feed(ReelFeedTab.trending, cursor: 'xyz');
      expect(page.items.map((r) => r.id), ['r1', 'r2']);
      expect(page.next, 'abc');
      expect(api.requests.last.queryParameters, {'tab': 'trending', 'limit': 8, 'cursor': 'xyz'});
    });

    test('my reels map page numbers onto the cursor', () async {
      api.on('GET /reels/me', [
        (200, {'data': [reelJson('r1', status: 'DRAFT')], 'page': 1, 'totalPages': 2, 'total': 30}),
      ]);
      final page = await repo.mine();
      expect(page.items.single.status, ReelStatus.draft);
      expect(page.next, '2');
    });

    test('search: #hashtag and category, no empty q', () async {
      api.on('GET /reels/search', [(200, {'data': <Object>[], 'nextCursor': null})]);
      await repo.search(query: '  ', hashtag: 'pongal', categoryId: 2);
      expect(api.requests.last.queryParameters, {'hashtag': 'pongal', 'categoryId': 2});
    });

    test('upload sends the edit decisions, the publish details and the video as multipart', () async {
      api.on('POST /reels/uploads', [(202, reelJson('r9', status: 'PROCESSING'))]);
      final reel = await repo.upload(
        const ReelSource(name: 'clip.MOV', size: 3, bytes: [1, 2, 3]),
        const ReelEdit(
          trimStartMs: 1000,
          trimEndMs: 31000,
          coverTimeMs: 5000,
          trackId: 't1',
          trackStartMs: 12000,
          originalVolume: 40,
          musicVolume: 80,
        ),
        const ReelDetails(caption: 'Pongal', hashtags: ['pongal', 'kolam'], categoryId: 2, location: 'Chennai'),
      );
      expect(reel.status, ReelStatus.processing);
      final form = api.requests.last.data as FormData;
      // There is no draft resting state any more: the publish details (and the
      // rights confirmation) ride along with the source file in one request.
      expect(Map.fromEntries(form.fields.where((f) => f.key != 'hashtags[]')), {
        'trimStartMs': '1000',
        'trimEndMs': '31000',
        'coverTimeMs': '5000',
        'coverFocusX': '50',
        'coverFocusY': '50',
        'muted': 'false',
        'trackId': 't1',
        'trackStartMs': '12000',
        'musicVolume': '80',
        'originalVolume': '40',
        'rightsConfirmed': 'true',
        'caption': 'Pongal',
        'visibility': 'PUBLIC',
        'categoryId': '2',
        'location': 'Chennai',
      });
      expect(form.fields.where((f) => f.key == 'hashtags[]').map((f) => f.value), ['pongal', 'kolam']);
      final file = form.files.single;
      expect(file.key, 'video');
      expect(file.value.filename, 'clip.MOV');
      expect(file.value.contentType.toString(), 'video/quicktime');
    });

    test('no music: no track fields are sent', () {
      const edit = ReelEdit(trimStartMs: 0, trimEndMs: 9000, coverTimeMs: 0, muted: true, originalVolume: 0);
      expect(edit.toFields().keys, containsAll(['trimStartMs', 'trimEndMs', 'coverTimeMs', 'muted', 'originalVolume']));
      expect(edit.toFields().containsKey('trackId'), isFalse);
      expect(edit.toFields()['muted'], 'true');
    });

    test('details then publish with the rights confirmation', () async {
      api
        ..on('PATCH /reels/r1', [(200, reelJson('r1', status: 'DRAFT'))])
        ..on('POST /reels/r1/publish', [(200, reelJson('r1', status: 'PENDING'))]);
      await repo.updateDetails(
        'r1',
        const ReelDetails(caption: ' Pongal ', hashtags: ['pongal'], categoryId: 2, location: '  ', isPublic: false),
      );
      expect(ApiHarness.bodyOf(api.requests.last), {
        'caption': 'Pongal',
        'hashtags': ['pongal'],
        'categoryId': 2,
        'location': null,
        'visibility': 'PRIVATE',
      });
      final published = await repo.publish('r1');
      expect(published.status, ReelStatus.pending);
      expect(ApiHarness.bodyOf(api.requests.last), {'rightsConfirmed': true});
    });

    test('hashtags: letters in any script, digits and underscore', () {
      for (final ok in ['pongal', 'கோலம்', 'food_2026']) {
        expect(reelHashtagPattern.hasMatch(ok), isTrue, reason: ok);
      }
      for (final bad in ['two words', 'a-b', '#x', '']) {
        expect(reelHashtagPattern.hasMatch(bad), isFalse, reason: bad);
      }
      expect(const ReelSource(name: 'a.webm', size: 1, bytes: [1]).subtype, 'webm');
      expect(const ReelSource(name: 'a.avi', size: 1, bytes: [1]).isAccepted, isFalse);
    });

    test('report sends the reason code and details', () async {
      api.on('POST /reports', [(201, {'id': 'rep1'})]);
      await repo.report('r1', ReelReportReason.copyright, details: ' my song ');
      expect(ApiHarness.bodyOf(api.requests.last), {
        'targetType': 'REEL',
        'targetId': 'r1',
        'reason': 'COPYRIGHT',
        'details': 'my song',
      });
    });
  });

  group('ReelListController like/save', () {
    late ApiHarness api;
    late ProviderContainer container;
    final provider = reelFeedProvider(ReelFeedTab.latest);

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
      api.on('GET /reels/feed', [
        (200, {'data': [reelJson('r1', likes: 3)], 'nextCursor': null}),
      ]);
      container = ProviderContainer(overrides: [reelsRepositoryProvider.overrideWithValue(ReelsRepository(api.dio))]);
      addTearDown(container.dispose);
      container.listen(provider, (_, _) {});
      await container.read(provider.future);
    });

    Reel current() => container.read(provider).value!.items.single;

    test('like takes the server count', () async {
      api.on('POST /reels/r1/like', [(201, {'likeCount': 10})]);
      await container.read(provider.notifier).toggleLike('r1');
      expect(current().isLiked, isTrue);
      expect(current().likes, 10);
    });

    test('a refused like rolls back and rethrows', () async {
      api.on('POST /reels/r1/like', [(500, {'message': 'boom'})]);
      await expectLater(container.read(provider.notifier).toggleLike('r1'), throwsA(isA<ApiException>()));
      expect(current().isLiked, isFalse);
      expect(current().likes, 3);
    });

    test('"already saved" (409) counts as saved', () async {
      api.on('POST /reels/r1/save', [(409, {'message': 'Reel already saved', 'code': 'REEL_ALREADY_SAVED'})]);
      await container.read(provider.notifier).toggleSave('r1');
      expect(current().isSaved, isTrue);
    });
  });

  group('ReelViewTracker', () {
    late ApiHarness api;
    late ReelViewTracker tracker;

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
      api.on('POST /reels/r1/view', [(200, {'counted': true})]);
      tracker = ReelViewTracker(ReelsRepository(api.dio));
    });

    final reel = Reel.fromJson(reelJson('r1'));

    test('too short is not a view; long enough is reported once', () async {
      tracker.report(reel, watched: const Duration(seconds: 2), completed: false, minWatchMs: 3000);
      tracker.report(reel, watched: const Duration(seconds: 4), completed: false, minWatchMs: 3000);
      tracker.report(reel, watched: const Duration(seconds: 9), completed: true, minWatchMs: 3000);
      await pumpEventQueue(); // the request runs through Dio's async interceptors
      expect(api.requests.where((r) => r.path == '/reels/r1/view').length, 1);
      expect(ApiHarness.bodyOf(api.requests.last), {'watchMs': 4000, 'completed': false});
    });

    test('own reels and unpublished reels are never counted', () async {
      final own = Reel.fromJson({...reelJson('r1'), 'isOwner': true});
      final pending = Reel.fromJson(reelJson('r1', status: 'PENDING'));
      tracker
        ..report(own, watched: const Duration(seconds: 30), completed: true, minWatchMs: 3000)
        ..report(pending, watched: const Duration(seconds: 30), completed: true, minWatchMs: 3000);
      await pumpEventQueue(); // the request runs through Dio's async interceptors
      expect(api.requests, isEmpty);
    });
  });

  test('reel notifications open the player or the editor', () {
    expect(NotificationDisplay.route('REEL_APPROVED', 'r1', isAdmin: false), AppRoutes.reelDetail('r1'));
    for (final type in ['REEL_READY', 'REEL_FAILED', 'REEL_REJECTED']) {
      expect(NotificationDisplay.route(type, 'r1', isAdmin: false), '/reels/r1/edit');
    }
    expect(NotificationDisplay.route('REEL_REMOVED', 'r1', isAdmin: false), isNull);
    expect(AppRoutes.reelsExplore(hashtag: 'பொங்கல்'), startsWith('/reels/explore?tag='));
  });
}
