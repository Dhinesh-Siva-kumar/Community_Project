import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/core/network/api_exception.dart';
import 'package:tamilya/features/feed/data/datasources/feed_remote_data_source.dart';
import 'package:tamilya/features/feed/data/repositories/feed_repository_impl.dart';
import 'package:tamilya/features/feed/domain/entities/post.dart';

import '../../../helpers/api_harness.dart';
import '../../../helpers/fixtures.dart';

void main() {
  late ApiHarness api;
  late FeedRepositoryImpl repo;

  setUpAll(() => registerFallbackValue(RequestOptions()));

  setUp(() async {
    api = ApiHarness();
    await api.signIn();
    repo = FeedRepositoryImpl(FeedRemoteDataSource(api.dio));
  });

  test('joined feed asks for joined=true and maps the post shape', () async {
    api.on('GET /posts', [
      (200, paged([postJson(type: 'HELP', likes: 4, comments: 2, isLiked: true)])),
    ]);

    final posts = await repo.getJoinedFeed();

    final q = api.request('GET /posts').queryParameters;
    expect(q['joined'], 'true');
    expect(q['limit'], 20);
    final p = posts.single;
    expect(p.type, PostType.help);
    expect(p.likeCount, 4);
    expect(p.commentCount, 2);
    expect(p.isLiked, isTrue);
    expect(p.isSaved, isFalse);
    expect(p.images, isEmpty);
    expect(p.video, isNull);
    expect(p.author.name, 'Priya S');
    expect(p.author.isTrusted, isTrue);
    expect(p.communityName, 'Chennai Tamils');
    expect(p.createdAt!.toUtc(), DateTime.utc(2026, 10, 7, 10));
  });

  test('unknown post types fall back to general', () async {
    api.on('GET /posts', [
      (200, paged([postJson(type: 'SOMETHING_NEW')])),
    ]);
    expect((await repo.getJoinedFeed()).single.type, PostType.general);
  });

  test('like / unlike return the server like count', () async {
    api
      ..on('POST /posts/p1/like', [(201, {'message': 'Post liked successfully', 'likeCount': 5})])
      ..on('DELETE /posts/p1/like', [(200, {'message': 'Post unliked successfully', 'likeCount': 4})]);

    expect(await repo.like('p1'), 5);
    expect(await repo.unlike('p1'), 4);
  });

  test('a 409 on like surfaces as ApiException with its status', () async {
    api.on('POST /posts/p1/like', [
      (409, {'statusCode': 409, 'message': 'You have already liked this post'}),
    ]);
    await expectLater(
      repo.like('p1'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 409)),
    );
  });

  test('comments parse, tolerating a missing user', () async {
    api.on('GET /posts/p1/comments', [
      (200, paged([
        {'id': 'c1', 'content': 'Nice', 'postId': 'p1', 'createdAt': '2026-10-07T10:00:00.000Z',
          'user': {'id': 'u3', 'userName': 'kavi', 'displayName': 'Kavi', 'avatar': null}},
      ])),
    ]);
    api.on('POST /posts/p1/comments', [
      (201, {'id': 'c2', 'content': 'Thanks', 'postId': 'p1', 'userId': 'u1', 'createdAt': '2026-10-07T11:00:00.000Z'}),
    ]);

    final list = await repo.getComments('p1');
    expect(list.single.author?.name, 'Kavi');

    final added = await repo.addComment('p1', 'Thanks');
    expect(added.content, 'Thanks');
    expect(added.author, isNull);
    expect(ApiHarness.bodyOf(api.request('POST /posts/p1/comments')), {'content': 'Thanks'});
  });

  test('server errors and malformed bodies become ApiException', () async {
    api.on('GET /posts', [(500, {'statusCode': 500, 'message': 'Internal server error'})]);
    await expectLater(repo.getJoinedFeed(), throwsA(isA<ApiException>()));

    api.on('GET /posts', [(200, {'unexpected': true})]);
    await expectLater(
      repo.getJoinedFeed(),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'MALFORMED_RESPONSE')),
    );
  });
}
