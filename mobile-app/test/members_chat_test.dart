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

    await tester.tap(find.text('Message'));
    await tester.pumpAndSettle();

    // Landed in the conversation (history comes from the fake chat repository).
    expect(find.text('Vanakkam! How can I help?'), findsOneWidget);
    expect(find.text('Anbu Selvan'), findsOneWidget); // app bar title passed from the profile
  });
}
