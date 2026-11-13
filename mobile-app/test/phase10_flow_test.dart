import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/auth/domain/entities/app_user.dart';
import 'package:tamilya/features/chat/data/chat_repository.dart';
import 'package:tamilya/features/student_connect/data/admin_students_repository.dart';
import 'package:tamilya/features/student_connect/data/student_connect_repository.dart';

import 'helpers/api_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/fixtures.dart';

void main() {
  group('repository', () {
    late ApiHarness api;

    setUpAll(() => registerFallbackValue(RequestOptions()));

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
    });

    test('config, register, mentor apply', () async {
      final repo = StudentConnectRepositoryImpl(api.dio);
      api
        ..on('GET /student-connect/config', [
          (200, {'model': 'IN_APP_CHAT', 'chatEnabled': true, 'paidMentoringSelectable': true,
            'guidanceAreaGroups': {'visa_preparation': ['visa_preparation', 'pre_departure']}}),
        ])
        ..on('POST /student-connect/register', [(201, {'userId': 'u1', 'firstName': 'Jo', 'verificationStatus': 'pending'})])
        ..on('POST /student-connect/mentor/apply', [(201, {'userId': 'u1', 'firstName': 'Jo', 'mentorStatus': 'pending'})])
        ..on('POST /student-connect/verification-document', [(201, {'document': 'abc.png', 'name': 'id.png'})]);

      final cfg = await repo.config();
      expect(cfg.chatEnabled, isTrue);
      expect(cfg.guidanceGroups['visa_preparation'], ['visa_preparation', 'pre_departure']);

      final p = await repo.register({'firstName': 'Jo', 'countryId': 99});
      expect(p.raw['verificationStatus'], 'pending');
      expect(ApiHarness.bodyOf(api.requests.last), {'firstName': 'Jo', 'countryId': 99});

      expect((await repo.applyMentor({'guidanceAreas': ['visa_preparation']})).mentorStatus, 'pending');

      expect(await repo.uploadDocument('id.png', [1], 'image/png'), 'abc.png');
    });

    test('chat: conversations, history, send, read, devices', () async {
      final repo = ChatRepositoryImpl(api.dio);
      api
        ..on('GET /chat/conversations', [
          (200, [
            {'id': 't1', 'contextType': 'student_connect', 'otherUser': {'id': 's2', 'displayName': 'Anbu', 'avatar': null},
              'lastMessagePreview': 'Hi', 'lastMessageAt': '2026-10-07T10:00:00.000Z', 'unreadCount': 2},
          ]),
        ])
        ..on('POST /chat/conversations', [
          (200, {'id': 't1', 'otherUser': {'id': 's2', 'displayName': 'Anbu'}, 'unreadCount': 0}),
        ])
        ..on('GET /chat/conversations/t1/messages', [
          (200, [{'id': 'm1', 'conversationId': 't1', 'senderId': 's2', 'text': 'Hi',
            'createdAt': '2026-10-07T10:00:00.000Z', 'deliveredAt': '2026-10-07T10:00:01.000Z', 'readAt': null}]),
        ])
        ..on('POST /chat/conversations/t1/messages', [
          (201, {'id': 'm2', 'conversationId': 't1', 'senderId': 'u1', 'text': 'Hello',
            'createdAt': '2026-10-07T10:01:00.000Z', 'deliveredAt': null, 'readAt': null}),
        ])
        ..on('POST /chat/conversations/t1/read', [(200, {'message': 'Marked as read'})])
        ..on('GET /chat/unread-count', [(200, {'count': 3})])
        ..on('POST /chat/devices', [(200, {'message': 'Device registered'})])
        ..on('DELETE /chat/devices', [(200, {'message': 'Device unregistered'})]);

      final t = (await repo.conversations()).single;
      expect((t.otherName, t.unread), ('Anbu', 2));
      await repo.start('s2');
      expect(ApiHarness.bodyOf(api.requests.last), {'otherUserId': 's2', 'contextType': 'direct'});

      final m = (await repo.messages('t1')).single;
      expect((m.senderId, m.status), ('s2', MessageStatus.delivered));
      expect(api.requests.last.queryParameters, {'limit': 30});

      final sent = await repo.send('t1', ' Hello ');
      expect((sent.text, sent.status), ('Hello', MessageStatus.sent));
      expect(ApiHarness.bodyOf(api.requests.last), {'text': 'Hello'});

      await repo.markRead('t1');
      expect(await repo.unreadCount(), 3);
      await repo.registerDevice('tok-1234567890', 'android');
      expect(ApiHarness.bodyOf(api.requests.last), {'token': 'tok-1234567890', 'platform': 'android'});
      await repo.unregisterDevice('tok-1234567890');
    });

    test('admin students: stats, profiles, actions, reports', () async {
      final repo = AdminStudentsRepository(api.dio);
      api
        ..on('GET /student-connect/admin/stats', [(200, {'total': 5, 'verified': 2, 'pending': 1, 'needsInfo': 1, 'mentors': 1, 'pendingMentors': 0, 'openReports': 3})])
        ..on('GET /student-connect/admin/profiles', [
          (200, paged([{'userId': 's1', 'displayName': 'Divya', 'status': 'needs_info', 'isActive': false, 'mentorStatus': 'none'}])),
        ])
        ..on('PATCH /student-connect/admin/profiles/s1/status', [(200, {'message': 'ok'})])
        ..on('POST /student-connect/admin/profiles/s1/revoke-mentor', [(200, {'message': 'ok'})])
        ..on('GET /student-connect/admin/reports', [
          (200, paged([{'id': 'r1', 'reason': 'spam', 'status': 'open', 'reporter': {'displayName': 'A'}, 'target': {'id': 's2', 'firstName': 'B'}}])),
        ])
        ..on('PATCH /student-connect/admin/reports/r1', [(200, {'message': 'Report updated'})]);

      expect((await repo.stats()).openReports, 3);
      final s = (await repo.profiles(status: 'needs_info')).items.single;
      expect(api.requests.last.queryParameters['status'], 'needs_info');
      expect(s.isActive, isFalse);
      await repo.setActive('s1', true);
      expect(ApiHarness.bodyOf(api.requests.last), {'isActive': true});
      await repo.revokeMentor('s1', 'Inactive');
      expect(ApiHarness.bodyOf(api.requests.last), {'reason': 'Inactive'});
      final r = (await repo.reports()).items.single;
      expect(r.target, 'B');
      expect(r.targetUserId, 's2');
      await repo.resolveReport('r1', dismiss: false, note: 'ok', deactivateTarget: true);
      expect(ApiHarness.bodyOf(api.requests.last), {'status': 'reviewed', 'adminNote': 'ok', 'deactivateTarget': true});
    });
  });

  group('screens', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    Future<void> pumpApp(
      WidgetTester tester,
      AppUser user, {
      FakeStudentConnectRepository? sc,
      FakeChatRepository? chat,
      FakeAdminStudentsRepository? admin,
    }) async {
      tester.view
        ..physicalSize = const Size(800, 2400)
        ..devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: signedInOverrides(user, studentConnect: sc, chat: chat, adminStudents: admin),
          child: const TamilyaApp(),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> openStudentConnect(WidgetTester tester) async {
      await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
      await tap(tester, find.text('Student Connect'));
    }

    testWidgets('register a student profile', (tester) async {
      final sc = FakeStudentConnectRepository();
      await pumpApp(tester, testUser, sc: sc);
      await openStudentConnect(tester);

      await tap(tester, find.text('Create my student profile'));
      expect(find.text('Join Student Connect'), findsOneWidget);
      await tap(tester, find.widgetWithText(InputDecorator, 'Country *'));
      await tap(tester, find.text('India').last);
      await tester.enterText(find.widgetWithText(TextFormField, 'Course *'), 'MSc Computer Science');
      await tap(tester, find.widgetWithText(ChoiceChip, "Master's"));
      await tester.enterText(find.widgetWithText(TextFormField, 'Year of study *'), '1st year');
      await tester.enterText(find.widgetWithText(TextFormField, 'Short intro *'), 'Moving to Leeds this autumn.');
      await tap(tester, find.text('Create my profile'));

      final body = sc.registered.single;
      expect(body['firstName'], 'Jo');
      expect(body['countryId'], 99);
      expect(body['studyLevel'], "Master's");
      expect(body['languages'], ['Tamil', 'English']);
      expect(find.text('Profile created — an admin will verify it.'), findsOneWidget);
    });

    testWidgets('verified student applies to mentor and chats', (tester) async {
      final sc = FakeStudentConnectRepository()
        ..mine = const StudentProfile(userId: 'u1', firstName: 'Jo', verified: true, mentorStatus: 'none');
      final chat = FakeChatRepository();
      await pumpApp(tester, testUser, sc: sc, chat: chat);
      await openStudentConnect(tester);

      await tap(tester, find.text('Become a mentor'));
      await tap(tester, find.text('Apply'));
      expect(find.text('Pick at least one area you can help with.'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilterChip, 'Visa preparation'));
      await tap(tester, find.text('Apply'));
      expect(sc.mentorBodies.single['guidanceAreas'], ['visa_preparation']);
      expect(sc.mentorBodies.single.containsKey('mentorBio'), isFalse);

      await tap(tester, find.text('Chats'));
      await tap(tester, find.text('Anbu'));
      expect(find.text('Vanakkam! How can I help?'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Message'), 'I need help with my visa');
      await tap(tester, find.byTooltip('Send'));
      expect(chat.sentMessages, ['I need help with my visa']);
      expect(find.text('I need help with my visa'), findsOneWidget);
    });

    testWidgets('admin students: directory actions and reports', (tester) async {
      final admin = FakeAdminStudentsRepository();
      await pumpApp(tester, testAdmin, admin: admin);
      await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
      await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text('Students')));

      // Overview first.
      expect(find.text('Awaiting review'), findsOneWidget);
      expect(find.text('United Kingdom'), findsOneWidget);
      await tap(tester, find.widgetWithText(Tab, 'Students'));

      expect(find.text('Divya'), findsOneWidget);
      expect(find.text('Total 2'), findsOneWidget);
      await tap(tester, find.byTooltip('Actions').first);
      await tap(tester, find.text('Revoke mentor'));
      await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'Not active');
      await tester.pump();
      await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Revoke')));
      expect(admin.actions.single, 'revoke-mentor:s1:Not active');

      await tap(tester, find.text('Reports (1)'));
      expect(find.text('Divya reported Anbu'), findsOneWidget);
      await tap(tester, find.text('Dismiss'));
      await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Dismiss')));
      expect(admin.actions.last, 'report:r1:true:false');
    });
  });
}
