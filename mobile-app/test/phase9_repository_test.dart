import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/core/reference/reference_data.dart';
import 'package:tamilya/features/community/data/datasources/community_remote_data_source.dart';
import 'package:tamilya/features/community/data/repositories/community_repository_impl.dart';
import 'package:tamilya/features/community/domain/entities/community.dart';
import 'package:tamilya/features/community/domain/repositories/community_repository.dart';
import 'package:tamilya/features/feed/domain/entities/post.dart';
import 'package:tamilya/features/listings/data/listings_repository_impl.dart';
import 'package:tamilya/features/listings/domain/listing.dart';

import 'helpers/api_harness.dart';
import 'helpers/fixtures.dart';

void main() {
  late ApiHarness api;

  setUpAll(() => registerFallbackValue(RequestOptions()));

  setUp(() async {
    api = ApiHarness();
    await api.signIn();
  });

  final png = PickedImage(name: 'a.png', bytes: Uint8List.fromList([1, 2]));

  group('communities', () {
    late CommunityRepositoryImpl repo;
    setUp(() => repo = CommunityRepositoryImpl(CommunityRemoteDataSource(api.dio)));

    test('create sends the full flag set; no category → no_category', () async {
      api.on('POST /communities', [(201, {'id': 'c9', 'name': 'Salem Runners', 'status': 'PENDING'})]);

      final c = await repo.createCommunity(const CommunityInput(
        name: ' Salem Runners ',
        description: 'We run',
        image: '/uploads/communities/x.png',
        country: 'India',
        countryId: 99,
        isPrivate: true,
        rules: ['Be kind', '  '],
      ));

      expect(c.status, 'PENDING');
      expect(ApiHarness.bodyOf(api.requests.last), {
        'name': 'Salem Runners',
        'description': 'We run',
        'image': '/uploads/communities/x.png',
        'interest_ids': <int>[],
        'no_category': true,
        'country': 'India',
        'country_id': 99,
        'is_private': true,
        'is_global': false,
        'is_default': false,
        'community_modes': ['ENQUIRE'],
        'community_type': 'INDIVIDUAL',
        'rules': ['Be kind'],
      });
    });

    test('my communities, update, delete', () async {
      api
        ..on('GET /communities/created', [(200, paged([{'id': 'c9', 'name': 'X', 'status': 'NEEDS_INFO', 'rejection_reason': 'Add rules', 'interest_ids': [2], 'country_id': 99}]))])
        ..on('PUT /communities/c9', [(200, {'id': 'c9', 'name': 'X2'})])
        ..on('DELETE /communities/c9', [(200, {'message': 'Community deleted successfully'})]);

      final c = (await repo.myCommunities()).items.single;
      expect(c.needsInfo, isTrue);
      expect(c.interestIds, [2]);
      expect(c.countryId, 99);
      await repo.updateCommunity('c9', const CommunityInput(name: 'X2', description: 'd', country: 'India', countryId: 99, isPrivate: false));
      expect(ApiHarness.bodyOf(api.requests.last)['is_global'], isTrue);
      await repo.deleteCommunity('c9');
      expect(api.requests.last.method, 'DELETE');
    });

    test('post edit: JSON keeps / clears images; multipart repeats kept paths', () async {
      api.on('PUT /posts/p1', [(200, {...postJson(id: 'p1'), 'status': 'PENDING'})]);

      await repo.updatePost('p1', content: 'Hi', type: PostType.help, keepImages: const []);
      expect(ApiHarness.bodyOf(api.requests.last), {'content': 'Hi', 'type': 'HELP', 'images': <String>[], 'video': ''});

      await repo.updatePost('p1', content: 'Hi', type: PostType.general, keepImages: const ['/uploads/a.png'], newImages: [png]);
      final form = api.requests.last.data as FormData;
      expect(form.fields.where((f) => f.key == 'images').map((f) => f.value), ['/uploads/a.png']);
      expect(form.files.single.key, 'images');
    });

    test('create post with a video uses the video field', () async {
      api.on('POST /posts', [(201, {...postJson(id: 'p2'), 'status': 'PENDING'})]);
      await repo.createPost(
        communityId: 'c1',
        content: 'Clip',
        type: PostType.general,
        video: PickedVideo(name: 'clip.mp4', bytes: Uint8List.fromList([0])),
      );
      final form = api.requests.last.data as FormData;
      expect(form.files.single.key, 'video');
      expect(form.files.single.value.contentType.toString(), 'video/mp4');
    });
  });

  group('listings', () {
    late ListingsRepositoryImpl repo;
    setUp(() => repo = ListingsRepositoryImpl(api.dio));

    test('save without files sends JSON (nulls dropped)', () async {
      api.on('POST /jobs', [(201, {'id': 'j9', 'title': 'Cook', 'status': 'PENDING', 'userId': 'u1'})]);
      final j = await repo.save(ListingKind.jobs, {'title': 'Cook', 'description': 'Cook food', 'expMin': null, 'skills': ['a']});
      expect(j.ownerId, 'u1');
      expect(ApiHarness.bodyOf(api.requests.last), {'title': 'Cook', 'description': 'Cook food', 'skills': ['a']});
    });

    test('save with files: multipart, lists repeated, maps as JSON', () async {
      api.on('PUT /business/b1', [(200, {'id': 'b1', 'name': 'Shop', 'status': 'PENDING'})]);
      await repo.save(
        ListingKind.business,
        {'name': 'Shop', 'openingHoursJson': {'mode': 'SAME'}, 'tags': ['x', 'y'], 'isActive': true},
        id: 'b1',
        files: {'logo': [png], 'images': [png, png]},
      );
      final form = api.requests.last.data as FormData;
      expect(form.fields, contains(isA<MapEntry<String, String>>().having((e) => e.value, 'v', '{"mode":"SAME"}')));
      expect(form.fields.where((f) => f.key == 'tags').map((f) => f.value), ['x', 'y']);
      expect(form.fields.firstWhere((f) => f.key == 'isActive').value, 'true');
      expect(form.files.map((f) => f.key), ['logo', 'images', 'images']);
    });

    test('delete', () async {
      api.on('DELETE /events/e1', [(200, {'message': 'Event deleted successfully'})]);
      await repo.delete(ListingKind.events, 'e1');
      expect(api.requests.single.path, '/events/e1');
    });
  });

  test('reference data: master-data lists and image upload', () async {
    final repo = ReferenceRepository(api.dio);
    api
      ..on('GET /master-data/interests', [(200, {'success': true, 'count': 1, 'data': [{'interest_id': 3, 'interest_name': 'Sports'}]})])
      ..on('GET /master-data/states', [(200, {'success': true, 'count': 1, 'data': [{'id': 7, 'name': 'Tamil Nadu', 'countryId': 99}]})])
      ..on('POST /upload', [(201, {'path': '/uploads/communities/x.png'})]);

    expect((await repo.interests()).single.intId, 3);
    expect((await repo.states(99)).single.name, 'Tamil Nadu');
    expect(api.requests.last.queryParameters, {'countryId': 99});
    expect(await repo.uploadImage(folder: 'communities', filename: 'x.png', bytes: [1], subtype: 'png'), '/uploads/communities/x.png');
    final form = api.requests.last.data as FormData;
    expect(form.fields.single, isA<MapEntry<String, String>>().having((e) => e.value, 'folder', 'communities'));
    expect(form.files.single.key, 'file');
  });
}
