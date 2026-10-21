import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/core/network/api_exception.dart';
import 'package:tamilya/features/feed/data/repositories/feed_repository_impl.dart';
import 'package:tamilya/features/feed/domain/entities/post.dart';
import 'package:tamilya/features/feed/domain/repositories/feed_repository.dart';
import 'package:tamilya/features/feed/presentation/controllers/comments_controller.dart';
import 'package:tamilya/features/feed/presentation/controllers/feed_controller.dart';

class MockFeedRepository extends Mock implements FeedRepository {}

const _author = PostAuthor(id: 'u2', userName: 'priya', displayName: 'Priya');

Post _post(
  String id, {
  PostType type = PostType.general,
  int likes = 0,
  int comments = 0,
  bool liked = false,
  bool saved = false,
  int day = 1,
}) =>
    Post(
      id: id,
      content: 'post $id',
      type: type,
      author: _author,
      communityId: 'c1',
      communityName: 'Chennai Tamils',
      createdAt: DateTime(2026, 10, day),
      likeCount: likes,
      commentCount: comments,
      isLiked: liked,
      isSaved: saved,
    );

void main() {
  late MockFeedRepository repo;
  late ProviderContainer container;

  FeedController controller() => container.read(feedControllerProvider.notifier);
  Post current(String id) =>
      container.read(feedControllerProvider).requireValue.firstWhere((p) => p.id == id);

  setUp(() async {
    repo = MockFeedRepository();
    when(() => repo.getJoinedFeed(limit: any(named: 'limit')))
        .thenAnswer((_) async => [_post('p1', likes: 3), _post('p2', saved: true)]);
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [feedRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    // Keep the auto-disposed feed alive for the whole test.
    container.listen(feedControllerProvider, (_, _) {});
    await container.read(feedControllerProvider.future);
  });

  test('like is shown before the server answers, then takes its count', () async {
    final server = Completer<int>();
    when(() => repo.like('p1')).thenAnswer((_) => server.future);

    final pending = controller().toggleLike('p1');
    expect(current('p1').isLiked, isTrue);
    expect(current('p1').likeCount, 4);

    server.complete(10);
    await pending;
    expect(current('p1').likeCount, 10);
  });

  test('a failed like rolls back and rethrows', () async {
    when(() => repo.like('p1')).thenThrow(const ApiException(message: 'Server error', statusCode: 500));

    await expectLater(controller().toggleLike('p1'), throwsA(isA<ApiException>()));
    expect(current('p1').isLiked, isFalse);
    expect(current('p1').likeCount, 3);
  });

  test('"already liked" (409) keeps the liked state', () async {
    when(() => repo.like('p1')).thenThrow(const ApiException(message: 'Already liked', statusCode: 409));

    await controller().toggleLike('p1');
    expect(current('p1').isLiked, isTrue);
  });

  test('a second tap while a like is in flight is ignored', () async {
    final server = Completer<int>();
    when(() => repo.like('p1')).thenAnswer((_) => server.future);

    final first = controller().toggleLike('p1');
    await controller().toggleLike('p1');
    server.complete(4);
    await first;

    verify(() => repo.like('p1')).called(1);
    verifyNever(() => repo.unlike(any()));
    expect(current('p1').isLiked, isTrue);
  });

  test('a failed unsave restores the saved state', () async {
    when(() => repo.unsave('p2')).thenThrow(const ApiException(message: 'Offline', code: ApiException.networkCode));

    await expectLater(controller().toggleSave('p2'), throwsA(isA<ApiException>()));
    expect(current('p2').isSaved, isTrue);
  });

  test('adding a comment prepends it; the owning list bumps the count', () async {
    const existing = PostComment(id: 'c1', content: 'First');
    const added = PostComment(id: 'c2', content: 'Second');
    when(() => repo.getComments('p1', page: any(named: 'page'), limit: any(named: 'limit')))
        .thenAnswer((_) async => [existing]);
    when(() => repo.addComment('p1', 'Second')).thenAnswer((_) async => added);

    container.listen(postCommentsProvider('p1'), (_, _) {});
    await container.read(postCommentsProvider('p1').future);
    expect(await container.read(postCommentsProvider('p1').notifier).add('  Second '), isTrue);
    expect(await container.read(postCommentsProvider('p1').notifier).add('   '), isFalse);
    expect(container.read(postCommentsProvider('p1')).requireValue, [added, existing]);

    controller().incrementCommentCount('p1');
    expect(current('p1').commentCount, 1);
  });

  group('applyFeedTab', () {
    final posts = [
      _post('old-popular', likes: 5, comments: 1, day: 1),
      _post('new-help', type: PostType.help, likes: 1, day: 5),
      _post('tie-newer', likes: 6, day: 4),
      _post('mid', day: 3),
    ];

    test('all = newest first', () {
      expect(applyFeedTab(posts, FeedTab.all).map((p) => p.id), ['new-help', 'tie-newer', 'mid', 'old-popular']);
    });

    test('popular = likes + comments, ties newest first', () {
      expect(applyFeedTab(posts, FeedTab.popular).map((p) => p.id), ['tie-newer', 'old-popular', 'new-help', 'mid']);
    });

    test('type tabs filter', () {
      expect(applyFeedTab(posts, FeedTab.help).map((p) => p.id), ['new-help']);
      expect(applyFeedTab(posts, FeedTab.emergency), isEmpty);
    });
  });
}
