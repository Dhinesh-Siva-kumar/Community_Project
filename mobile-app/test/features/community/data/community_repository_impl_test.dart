import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/core/network/api_exception.dart';
import 'package:tamilya/features/community/data/datasources/community_remote_data_source.dart';
import 'package:tamilya/features/community/data/repositories/community_repository_impl.dart';
import 'package:tamilya/features/community/domain/entities/community.dart';
import 'package:tamilya/features/feed/domain/entities/post.dart';

import '../../../helpers/api_harness.dart';
import '../../../helpers/fixtures.dart';

Map<String, dynamic> communityRow({String id = 'c1', bool joined = false}) => {
      'id': id,
      'name': 'Chennai Tamils',
      'description': 'Tamils in Chennai',
      'image': '/uploads/c1.png',
      'location': 'Chennai',
      'country': 'India',
      'is_private': false,
      'is_global': true,
      'is_default': false,
      'is_active': true,
      'community_modes': ['HELP', 'ENQUIRE'],
      'community_type': 'INDIVIDUAL',
      'rules': ['Be kind', ''],
      'status': 'APPROVED',
      'rejection_reason': null,
      'created_by_id': 'u9',
      'created_at': '2026-09-01T10:00:00.000Z',
      'category_name': 'Culture',
      'createdById': 'u9',
      'createdAt': '2026-09-01T10:00:00.000Z',
      'createdBy': {'id': 'u9', 'userName': 'arun', 'displayName': 'Arun K'},
      '_count': {'members': 41, 'posts': 7},
      'is_joined': joined,
    };

void main() {
  late ApiHarness api;
  late CommunityRepositoryImpl repo;

  setUpAll(() => registerFallbackValue(RequestOptions()));

  setUp(() async {
    api = ApiHarness();
    await api.signIn();
    repo = CommunityRepositoryImpl(CommunityRemoteDataSource(api.dio));
  });

  test('list maps snake_case rows and keeps paging info', () async {
    api.on('GET /communities', [
      (200, {'data': [communityRow()], 'total': 25, 'page': 1, 'limit': 10, 'totalPages': 3}),
    ]);

    final page = await repo.list(search: '  chen ');

    expect(api.request('GET /communities').queryParameters, {'page': 1, 'limit': 10, 'search': 'chen'});
    expect(page.hasMore, isTrue);
    expect(page.total, 25);
    final c = page.items.single;
    expect(c.memberCount, 41);
    expect(c.postCount, 7);
    expect(c.categoryName, 'Culture');
    expect(c.visibilityLabel, 'Global');
    expect(c.rules, ['Be kind']);
    expect(c.postTypes, [PostType.general, PostType.help, PostType.enquiry]);
    expect(c.createdByName, 'Arun K');
    expect(c.isOwnedBy('u9'), isTrue);
  });

  test('joined filter is only sent when true', () async {
    api.on('GET /communities', [(200, paged([communityRow(joined: true)]))]);

    await repo.list(joinedOnly: true);
    expect(api.requests.last.queryParameters['joined'], 'true');

    await repo.list();
    expect(api.requests.last.queryParameters.containsKey('joined'), isFalse);
  });

  test('detail, join, leave and members', () async {
    api
      ..on('GET /communities/c1', [(200, communityRow(joined: true))])
      ..on('POST /communities/c1/join', [(201, {'message': 'Successfully joined the community'})])
      ..on('POST /communities/c1/leave', [(201, {'message': 'Successfully left the community'})])
      ..on('GET /communities/c1/members', [
        (200, paged([
          {'id': 'm1', 'communityId': 'c1', 'joinedAt': '2026-10-01T00:00:00.000Z',
            'user': {'id': 'u2', 'userName': 'priya', 'displayName': 'Priya', 'avatar': null, 'country': 'India'}},
        ])),
      ]);

    expect((await repo.getCommunity('c1')).isJoined, isTrue);
    await repo.join('c1');
    await repo.leave('c1');
    final members = await repo.members('c1');
    expect(members.items.single.name, 'Priya');
    expect(members.items.single.country, 'India');
  });

  test('already a member surfaces as 409', () async {
    api.on('POST /communities/c1/join', [
      (409, {'statusCode': 409, 'message': 'Already a member', 'code': 'ALREADY_MEMBER_COMMUNITY'}),
    ]);
    await expectLater(
      repo.join('c1'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'ALREADY_MEMBER_COMMUNITY')),
    );
  });

  test('community posts vs my posts (with moderation status)', () async {
    api
      ..on('GET /posts', [(200, paged([postJson()]))])
      ..on('GET /posts/mine', [
        (200, paged([
          {...postJson(id: 'mine'), 'status': 'NEEDS_INFO', 'rejectionReason': 'Add details'},
        ])),
      ]);

    await repo.communityPosts('c1', page: 2);
    expect(api.request('GET /posts').queryParameters, {'communityId': 'c1', 'page': 2, 'limit': 10});

    final mine = (await repo.myPosts('c1')).items.single;
    expect(mine.status, PostStatus.needsInfo);
    expect(mine.rejectionReason, 'Add details');
  });

  test('createPost without images sends JSON', () async {
    api.on('POST /posts', [(201, {...postJson(id: 'new'), 'status': 'PENDING'})]);

    final post = await repo.createPost(communityId: 'c1', content: '  Hello all  ', type: PostType.help);

    expect(post.status, PostStatus.pending);
    expect(ApiHarness.bodyOf(api.requests.single), {
      'content': 'Hello all',
      'type': 'HELP',
      'communityId': 'c1',
    });
  });

  test('createPost with images sends multipart image files', () async {
    api.on('POST /posts', [(201, {...postJson(id: 'new'), 'status': 'PENDING'})]);

    await repo.createPost(
      communityId: 'c1',
      content: 'Photos from the meetup',
      type: PostType.general,
      images: [
        PickedImage(name: 'a.PNG', bytes: Uint8List.fromList([1, 2, 3])),
        PickedImage(name: 'b.jpg', bytes: Uint8List.fromList([4, 5])),
      ],
    );

    final form = api.requests.single.data as FormData;
    expect(Map.fromEntries(form.fields), {
      'content': 'Photos from the meetup',
      'type': 'GENERAL',
      'communityId': 'c1',
    });
    expect(form.files.map((f) => f.key), ['images', 'images']);
    expect(form.files.map((f) => f.value.filename), ['a.PNG', 'b.jpg']);
    expect(form.files.first.value.contentType.toString(), 'image/png');
    expect(form.files.last.value.contentType.toString(), 'image/jpeg');
  });
}
