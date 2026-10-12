import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/student_connect/data/student_connect_repository.dart';

import 'helpers/api_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/fixtures.dart';

void main() {
  group('repository', () {
    late ApiHarness api;
    late StudentConnectRepositoryImpl repo;

    setUpAll(() => registerFallbackValue(RequestOptions()));

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
      repo = StudentConnectRepositoryImpl(api.dio);
    });

    test('me: 404 means not registered', () async {
      api.on('GET /student-connect/me', [
        (404, {'statusCode': 404, 'message': 'Student profile not found', 'code': 'STUDENT_PROFILE_NOT_FOUND'}),
      ]);
      expect(await repo.me(), isNull);
    });

    test('search maps public profiles; flags only sent when on', () async {
      api.on('GET /student-connect/search', [
        (200, {
          ...paged([
            {'userId': 'u5', 'firstName': 'Divya', 'photoUrl': null, 'course': 'CS', 'universityName': 'UofT',
              'cityFreeText': 'Toronto', 'countryName': 'Canada', 'verificationStatus': 'verified',
              'mentorStatus': 'verified', 'guidanceAreas': ['visa_preparation'], 'languages': ['Tamil'],
              'matchLevel': 'course', 'isConnected': false, 'isSaved': true, 'yearOfStudy': 2},
          ]),
          'summary': {'mentorsAtUniversity': null, 'mentorsForCourse': null},
        }),
      ]);

      final p = (await repo.search(q: ' cs ', mentorOnly: true)).items.single;
      expect(api.requests.last.queryParameters, {'page': 1, 'limit': 20, 'q': 'cs', 'mentorOnly': 'true'});
      expect(p.isMentor, isTrue);
      expect(p.verified, isTrue);
      expect(p.placeText, 'Toronto, Canada');
      expect(p.studyText, 'CS · UofT');
      expect(p.yearOfStudy, '2');
      expect(StudentProfile.areaLabel(p.guidanceAreas.single), 'Visa preparation');
    });

    test('requests split by direction; accept / decline; connect body', () async {
      api
        ..on('GET /student-connect/connections/requests', [
          (200, {
            'received': [
              {'id': 'r1', 'fromUserId': 'a', 'toUserId': 'me', 'message': 'Hi', 'status': 'pending', 'firstName': 'Anbu',
                'verified': true, 'createdAt': '2026-10-07T10:00:00.000Z'},
            ],
            'sent': [
              {'id': 'r2', 'fromUserId': 'me', 'toUserId': 'b', 'message': 'Hello', 'status': 'declined', 'firstName': 'Bala'},
            ],
          }),
        ])
        ..on('POST /student-connect/connections/requests/r1/accept', [(200, {'id': 'c1'})])
        ..on('POST /student-connect/connections/requests/r1/decline', [(200, {'message': 'Request declined'})])
        ..on('POST /student-connect/connections/requests', [(201, {'id': 'r3', 'status': 'pending'})])
        ..on('POST /student-connect/saved/u5', [(200, {'saved': true})]);

      final r = await repo.requests();
      expect(r.received.single.otherUserId, 'a');
      expect(r.sent.single.otherUserId, 'b');
      expect(r.sent.single.status, 'declined');

      await repo.respond('r1', accept: true);
      await repo.respond('r1', accept: false);
      await repo.requestConnection('u5', '  Hello there ');
      expect(ApiHarness.bodyOf(api.requests.last), {'toUserId': 'u5', 'message': 'Hello there'});
      expect(await repo.toggleSaved('u5'), isTrue);
    });
  });

  group('screens', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    Future<FakeStudentConnectRepository> pumpApp(WidgetTester tester, {StudentProfile? mine}) async {
      final repo = FakeStudentConnectRepository()..mine = mine;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: signedInOverrides(testUser, studentConnect: repo),
          child: const TamilyaApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NavigationDestination, 'More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Student Connect'));
      await tester.pumpAndSettle();
      return repo;
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('guest: discover, mentor filter, profile, save, connect needs registration', (tester) async {
      final repo = await pumpApp(tester);

      expect(find.textContaining("You're browsing as a guest"), findsOneWidget);
      expect(find.text('Divya'), findsOneWidget);
      expect(find.text('Anbu'), findsOneWidget);

      await tap(tester, find.widgetWithText(FilterChip, 'Mentors only'));
      expect(find.text('Anbu'), findsNothing);

      await tap(tester, find.text('Divya'));
      expect(find.text('Happy to help with applications.'), findsOneWidget);
      expect(find.text('Visa preparation'), findsOneWidget);

      await tap(tester, find.byTooltip('Save profile'));
      expect(repo.savedIds, {'s1'});

      await tap(tester, find.text('Connect'));
      await tap(tester, find.text('Send request'));
      expect(find.text('Register your student profile on the Tamilya website first.'), findsOneWidget);
      expect(repo.sentTo, isEmpty);
    });

    testWidgets('registered: connect, accept a request, see the connection', (tester) async {
      final repo = await pumpApp(
        tester,
        mine: const StudentProfile(userId: 'u1', firstName: 'Jo', verified: true),
      );
      expect(find.text('Your student profile is verified.'), findsOneWidget);

      await tap(tester, find.text('Divya'));
      await tap(tester, find.text('Connect'));
      await tap(tester, find.text('Send request'));
      expect(repo.sentTo, ['s1']);
      expect(find.text('Request sent'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tap(tester, find.text('Requests'));
      expect(find.text('Can you help with my visa?'), findsOneWidget);
      await tap(tester, find.text('Accept'));
      expect(repo.responses.single, ('r1', true));
      expect(find.text('No pending requests.'), findsOneWidget);

      await tap(tester, find.text('Connections'));
      expect(find.text('Anbu'), findsOneWidget);
    });
  });
}
