import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/search/search_screen.dart';
import 'package:tamilya/features/student_connect/data/student_connect_repository.dart';

import 'helpers/api_harness.dart';
import 'helpers/fakes.dart';

void main() {
  setUpAll(() => registerFallbackValue(RequestOptions()));

  test('discovery search maps every result type', () async {
    final api = ApiHarness();
    await api.signIn();
    api.on('GET /discovery/search', [
      (200, {
        'posts': [
          {'id': 'p1', 'content': 'Hello', 'community': {'name': 'Chennai'}, 'user': {'displayName': 'Kavi'}},
        ],
        'communities': [
          {'id': 'c1', 'name': 'Chennai', 'memberCount': 4, 'country': 'India'},
        ],
        'jobs': [
          {'id': 'j1', 'title': 'Teacher', 'companyName': 'Acme', 'city': 'Paris', 'country': 'France'},
        ],
        'businesses': [
          {'id': 'b1', 'name': 'Shop', 'category': {'name': 'Grocery'}},
        ],
        'events': <Object>[],
        'members': [
          {'id': 'u1', 'userName': 'anbu', 'displayName': 'Anbu'},
        ],
      }),
    ]);

    final r = await SearchRepository(api.dio).search('  che ');
    expect(api.requests.last.queryParameters, {'q': 'che', 'limit': 20});
    expect(r['posts']!.single.subtitle, 'Chennai · Kavi');
    expect(r['posts']!.single.route, '/posts/p1');
    expect(r['communities']!.single.subtitle, '4 members · India');
    expect(r['jobs']!.single.subtitle, 'Acme · Paris, France');
    expect(r['businesses']!.single.subtitle, 'Grocery');
    expect(r['events'], isEmpty);
    expect((r['members']!.single.title, r['members']!.single.avatar, r['members']!.single.route), ('Anbu', true, '/members/u1'));
  });

  test('student discover sends advanced filters', () async {
    final api = ApiHarness();
    await api.signIn();
    api.on('GET /student-connect/search', [(200, {'data': <Object>[], 'total': 0, 'page': 1, 'totalPages': 1})]);
    await StudentConnectRepositoryImpl(api.dio)
        .search(mentorOnly: true, filters: {'studyLevel': "Master's", 'availability': 'available'});
    expect(api.requests.last.queryParameters, containsPair('studyLevel', "Master's"));
    expect(api.requests.last.queryParameters, containsPair('availability', 'available'));
    expect(api.requests.last.queryParameters.containsKey('verifiedOnly'), isFalse);
  });

  group('filter sheets', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> pump(WidgetTester tester, List<Override> overrides) async {
      tester.view
        ..physicalSize = const Size(800, 2000)
        ..devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(retry: (_, _) => null, overrides: overrides, child: const TamilyaApp()));
      await tester.pumpAndSettle();
    }

    Finder inSheet(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);

    testWidgets('community list: sort + visibility filters reach the repository', (tester) async {
      final communities = FakeCommunityRepository();
      await pump(tester, signedInOverrides(testUser, communities: communities));
      await tap(tester, find.widgetWithText(NavigationDestination, 'Community'));
      await tap(tester, find.byTooltip('Filters'));
      await tap(tester, inSheet(find.widgetWithText(ChoiceChip, 'Trending')));
      await tap(tester, inSheet(find.widgetWithText(ChoiceChip, 'Private')));
      expect(communities.lastFilters, {'sortBy': 'members', 'visibility': 'private'});
      await tap(tester, inSheet(find.text('Clear filters')));
      expect(communities.lastFilters, isEmpty);
    });

    testWidgets('student discover: filters reach the repository', (tester) async {
      final sc = FakeStudentConnectRepository();
      await pump(tester, signedInOverrides(testUser, studentConnect: sc));
      await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
      await tap(tester, find.text('Student Connect'));
      await tap(tester, find.byTooltip('Filters'));
      await tap(tester, inSheet(find.widgetWithText(ChoiceChip, 'Graduate')));
      await tap(tester, inSheet(find.widgetWithText(ChoiceChip, 'Busy')));
      expect(sc.lastSearchFilters, {'graduateStatus': 'graduate', 'availability': 'busy'});
      await tap(tester, inSheet(find.text('Show results')));
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('2'), findsOneWidget); // filter badge
    });
  });
}
