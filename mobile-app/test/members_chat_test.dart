import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/members/data/members_repository.dart';

import 'helpers/api_harness.dart';
import 'helpers/fakes.dart';

class _FakeMembers implements MembersRepository {
  @override
  Future<Member> member(String id) async =>
      Member(id: id, displayName: 'Anbu Selvan', userName: 'anbu', occupation: 'Teacher', place: 'Chennai, India');

  @override
  Future<List<MemberCommunity>> communities(String id, {int page = 1, int limit = 20}) async => const [];

  @override
  Future<({List<MemberActivity> items, bool hasMore})> activity(String id, {int page = 1, int limit = 20}) async =>
      (items: const <MemberActivity>[], hasMore: false);
}

void main() {
  group('members repository', () {
    late ApiHarness api;

    setUpAll(() => registerFallbackValue(RequestOptions()));

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
    });

    test('maps the public member card', () async {
      api.on('GET /users/members/s2', [
        (200, {'id': 's2', 'displayName': 'Anbu', 'userName': 'anbu', 'avatar': null, 'occupation': null,
          'city': 'Chennai', 'state': null, 'country': 'India', 'joinedAt': '2026-01-05T10:00:00.000Z'}),
      ]);
      final m = await MembersRepositoryImpl(api.dio).member('s2');
      expect((m.displayName, m.place, m.occupation), ('Anbu', 'Chennai, India', null));
      expect(m.joinedAt, isNotNull);
      expect(m.hasAbout, isFalse);
    });

    test('maps the About fields', () async {
      api.on('GET /users/members/s2', [
        (200, {'id': 's2', 'displayName': 'Anbu', 'userName': 'anbu', 'bio': 'Teacher from Salem',
          'company': 'Acme', 'website': 'anbu.example', 'linkedinUrl': null, 'institution': 'Anna Univ',
          'course': 'MSc', 'interests': ['music', '', 3], 'isTrusted': true}),
      ]);
      final m = await MembersRepositoryImpl(api.dio).member('s2');
      expect((m.bio, m.company, m.linkedinUrl, m.institution, m.course), ('Teacher from Salem', 'Acme', null, 'Anna Univ', 'MSc'));
      expect(m.interests, ['music']);
      expect((m.isTrusted, m.hasAbout), (true, true));
    });

    test('lists a member\'s communities and activity', () async {
      api.on('GET /users/members/s2/communities', [
        (200, {'data': [{'id': 'c1', 'name': 'Chennai Tamils', 'description': null, 'image': null, 'isPrivate': true}],
          'total': 1, 'page': 1, 'limit': 20, 'totalPages': 1}),
      ]);
      api.on('GET /users/members/s2/activity', [
        (200, {'data': [
          {'type': 'POST', 'id': 'p1', 'text': 'Hello', 'postId': 'p1', 'communityId': 'c1', 'communityName': 'Chennai Tamils',
            'createdAt': '2026-01-05T10:00:00.000Z'},
          {'type': 'JOINED', 'id': 'c1', 'text': '', 'postId': null, 'communityId': 'c1', 'communityName': 'Chennai Tamils',
            'createdAt': '2026-01-04T10:00:00.000Z'},
        ], 'page': 1, 'limit': 20, 'hasMore': true}),
      ]);
      final repo = MembersRepositoryImpl(api.dio);
      final communities = await repo.communities('s2');
      expect((communities.single.name, communities.single.isPrivate), ('Chennai Tamils', true));
      final activity = await repo.activity('s2');
      expect(activity.items.map((a) => a.type), ['POST', 'JOINED']);
      expect((activity.items.first.postId, activity.items.last.postId), ('p1', null));
      expect(activity.hasMore, isTrue);
    });
  });

  testWidgets('member profile: Message opens a direct conversation', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final chat = FakeChatRepository();
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...signedInOverrides(testUser, chat: chat),
          membersRepositoryProvider.overrideWithValue(_FakeMembers()),
        ],
        child: const TamilyaApp(),
      ),
    );
    await tester.pumpAndSettle();

    unawaited(GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/members/s2'));
    await tester.pumpAndSettle();
    expect(find.text('Anbu Selvan'), findsOneWidget);
    // Same tabs as the web profile.
    for (final t in ['Photos', 'Posts', 'Activity', 'Communities', 'About']) {
      expect(find.text(t), findsWidgets, reason: t);
    }

    await tester.tap(find.text('Message'));
    await tester.pumpAndSettle();

    // Landed in the conversation (history comes from the fake chat repository).
    expect(find.text('Vanakkam! How can I help?'), findsOneWidget);
    expect(find.text('Anbu Selvan'), findsOneWidget); // app bar title passed from the profile
  });
}
