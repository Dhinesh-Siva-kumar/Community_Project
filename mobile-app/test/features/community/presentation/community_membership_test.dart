import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/core/network/json_utils.dart';
import 'package:tamilya/features/community/data/repositories/community_repository_impl.dart';
import 'package:tamilya/features/community/domain/entities/community.dart';
import 'package:tamilya/features/community/domain/repositories/community_repository.dart';
import 'package:tamilya/features/community/presentation/controllers/community_controllers.dart';

class MockCommunityRepository extends Mock implements CommunityRepository {}

Community _c(String id, {bool joined = false, int members = 5}) =>
    Community(id: id, name: 'Community $id', isJoined: joined, memberCount: members);

void main() {
  late MockCommunityRepository repo;
  late ProviderContainer container;

  CommunityListController controller() => container.read(communityListProvider.notifier);
  List<Community> items() => container.read(communityListProvider).requireValue.items;

  Future<void> start(List<Community> list) async {
    repo = MockCommunityRepository();
    when(() => repo.list(
          page: any(named: 'page'),
          search: any(named: 'search'),
          joinedOnly: any(named: 'joinedOnly'),
          filters: any(named: 'filters'),
        )).thenAnswer((_) async => Paged(items: list, total: list.length));
    when(() => repo.join(any())).thenAnswer((_) async {});
    when(() => repo.leave(any())).thenAnswer((_) async {});
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [communityRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    container.listen(communityListProvider, (_, _) {});
    await container.read(communityListProvider.future);
  }

  test('joining flips the card to Joined and counts the member', () async {
    await start([_c('a'), _c('b')]);

    await controller().setJoined(items().first, true);

    expect(items().first.isJoined, isTrue);
    expect(items().first.memberCount, 6);
    expect(items().last.isJoined, isFalse);
    verify(() => repo.join('a')).called(1);
  });

  test('leaving flips back to Join', () async {
    await start([_c('a', joined: true)]);

    await controller().setJoined(items().first, false);

    expect(items().first.isJoined, isFalse);
    expect(items().first.memberCount, 4);
  });

  test('leaving from the Joined tab removes the card and the count', () async {
    await start([_c('a', joined: true), _c('b', joined: true)]);
    container.read(communityQueryProvider.notifier).setScope(CommunityScope.joined);
    await container.read(communityListProvider.future);

    await controller().setJoined(items().first, false);

    expect([for (final c in items()) c.id], ['b']);
    expect(container.read(communityListProvider).requireValue.total, 1);
  });
}
