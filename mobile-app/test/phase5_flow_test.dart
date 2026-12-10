import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/core/network/api_exception.dart';
import 'package:tamilya/features/auth/domain/entities/app_user.dart';
import 'package:tamilya/features/community/domain/entities/community.dart';
import 'package:tamilya/features/profile/data/profile_repository_impl.dart';
import 'package:tamilya/features/profile/domain/profile.dart';

import 'helpers/api_harness.dart';
import 'helpers/fakes.dart';

void main() {
  group('repository', () {
    late ApiHarness api;
    late ProfileRepositoryImpl repo;

    setUpAll(() => registerFallbackValue(RequestOptions()));

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
      repo = ProfileRepositoryImpl(api.dio);
    });

    final profileJson = {
      'id': 'u1', 'userName': 'jo', 'displayName': 'Jo Kumar', 'role': 'USER', 'email': 'jo@x.com',
      'phoneNo': '+91 98', 'whatsappNo': '', 'avatar': '/uploads/profiles/a.png', 'country': 'India',
      'bio': 'Hi', 'isTrusted': true, 'profileCompletion': 75,
      'communities': [{'id': 'm1'}, {'id': 'm2'}], 'createdAt': '2026-01-01T00:00:00.000Z',
    };

    test('profile parsing', () async {
      api.on('GET /users/profile', [(200, profileJson)]);
      final p = await repo.getProfile();
      expect(p.profileCompletion, 75);
      expect(p.communityCount, 2);
      expect(p.whatsappNo, isNull); // blank → null
      expect(p.isTrusted, isTrue);
    });

    test('update sends JSON, or multipart with the avatar', () async {
      api.on('PUT /users/profile', [(200, profileJson)]);

      await repo.updateProfile(const ProfileUpdate(displayName: 'Jo K', bio: ''));
      expect(ApiHarness.bodyOf(api.requests.last), {'displayName': 'Jo K', 'bio': ''});

      await repo.updateProfile(
        const ProfileUpdate(displayName: 'Jo K'),
        avatar: PickedImage(name: 'me.webp', bytes: Uint8List.fromList([1])),
      );
      // The photo goes up alone as multipart, then the fields follow as JSON
      // (list fields such as interests don't survive multipart parsing).
      final form = api.requests[api.requests.length - 2].data as FormData;
      expect(form.files.single.key, 'avatar');
      expect(form.files.single.value.contentType.toString(), 'image/webp');
      expect(form.fields, isEmpty);
      expect(ApiHarness.bodyOf(api.requests.last), {'displayName': 'Jo K'});
    });

    test('profile parses and sends the extended fields', () async {
      api.on('GET /users/profile', [
        (200, {...profileJson, 'stateId': 4, 'cityId': 9, 'interests': ['music', ''], 'professionalCategory': 'Education',
          'occupationType': 'STUDENT', 'institution': 'Anna Univ', 'course': 'MSc', 'graduationYear': 2027}),
      ]);
      final p = await repo.getProfile();
      expect((p.stateId, p.cityId, p.occupationType), (4, 9, 'STUDENT'));
      expect(p.interests, ['music']);
      expect((p.institution, p.course, p.graduationYear, p.professionalCategory), ('Anna Univ', 'MSc', 2027, 'Education'));

      api.on('PUT /users/profile', [(200, profileJson)]);
      await repo.updateProfile(const ProfileUpdate(
        interests: ['music', 'film'], occupationType: 'STUDENT', graduationYear: '', stateId: 4, pincode: '600001',
      ));
      expect(ApiHarness.bodyOf(api.requests.last), {
        'stateId': 4, 'pincode': '600001', 'interests': ['music', 'film'], 'occupationType': 'STUDENT', 'graduationYear': '',
      });
    });

    test('change password sends both passwords to PUT /users/password', () async {
      api.on('PUT /users/password', [(200, {'success': true})]);
      await repo.changePassword(currentPassword: 'Old#Pass1', newPassword: 'New#Pass22');
      expect(ApiHarness.bodyOf(api.request('PUT /users/password')), {'currentPassword': 'Old#Pass1', 'newPassword': 'New#Pass22'});

      api.on('PUT /users/password', [(400, {'message': 'Your current password is incorrect', 'code': 'INVALID_CURRENT_PASSWORD'})]);
      await expectLater(
        repo.changePassword(currentPassword: 'bad', newPassword: 'New#Pass22'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Your current password is incorrect')),
      );
    });

    test('preferences round-trip', () async {
      api
        ..on('GET /notifications/preferences', [(200, {'mutedTypes': ['COMMUNITY_POST'], 'emailDigestEnabled': false})])
        ..on('PUT /notifications/preferences', [(200, {'mutedTypes': ['NEW_LIKE'], 'emailDigestEnabled': true})]);

      expect((await repo.getPreferences()).mutedTypes, {'COMMUNITY_POST'});
      final saved = await repo.setPreferences(
        const NotificationPreferences(mutedTypes: {'NEW_LIKE'}, emailDigestEnabled: true),
      );
      expect(ApiHarness.bodyOf(api.requests.last), {'mutedTypes': ['NEW_LIKE'], 'emailDigestEnabled': true});
      expect(saved.emailDigestEnabled, isTrue);
    });
  });

  group('screens', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    Future<FakeProfileRepository> pumpApp(WidgetTester tester, AppUser user) async {
      // A tall screen so the whole profile page and edit form are built.
      tester.view
        ..physicalSize = const Size(800, 2000)
        ..devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final profile = FakeProfileRepository(user);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: signedInOverrides(user, profile: profile),
          child: const TamilyaApp(),
        ),
      );
      await tester.pumpAndSettle();
      return profile;
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> openProfile(WidgetTester tester) async {
      await tap(tester, find.byTooltip('Account'));
      await tap(tester, find.text('Profile'));
    }

    testWidgets('view and edit profile; name updates across the app', (tester) async {
      final repo = await pumpApp(tester, testUser);
      await openProfile(tester);

      expect(find.text('My profile'), findsOneWidget);
      expect(find.text('Proud Chennaiite'), findsOneWidget);
      expect(find.text('Profile 60% complete'), findsOneWidget);

      await tap(tester, find.text('Edit profile'));
      await tester.enterText(find.widgetWithText(TextFormField, 'Display name'), 'J');
      await tap(tester, find.widgetWithText(FilledButton, 'Save changes'));
      expect(find.text('At least 2 characters'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Display name'), 'Jo Kumaran');
      await tester.enterText(find.widgetWithText(TextFormField, 'Occupation'), 'Teacher');
      await tap(tester, find.widgetWithText(FilledButton, 'Save changes'));

      expect(repo.lastUpdate?.displayName, 'Jo Kumaran');
      expect(repo.lastUpdate?.occupation, 'Teacher');
      expect(find.text('Profile 80% complete'), findsOneWidget);
      expect(find.text('Jo Kumaran'), findsOneWidget);

      // Home greeting uses the session user, which was updated too.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.textContaining('Jo', findRichText: true), findsWidgets);
    });

    testWidgets('saved posts: unsaving removes the post', (tester) async {
      await pumpApp(tester, testUser);
      await openProfile(tester);
      await tap(tester, find.text('Saved posts'));

      expect(find.text('A post I saved for later'), findsOneWidget);
      await tap(tester, find.byTooltip('Remove from saved'));
      expect(find.text('A post I saved for later'), findsNothing);
      expect(find.text('Posts you save appear here.'), findsOneWidget);
    });

    testWidgets('notification settings toggle muted types', (tester) async {
      final repo = await pumpApp(tester, testUser);
      await openProfile(tester);
      await tap(tester, find.text('Notification settings'));

      final communityPosts = find.widgetWithText(SwitchListTile, 'New posts in my communities');
      expect(tester.widget<SwitchListTile>(communityPosts).value, isFalse); // muted by default
      await tap(tester, communityPosts);
      expect(repo.prefs.mutedTypes.contains('COMMUNITY_POST'), isFalse);

      await tap(tester, find.widgetWithText(SwitchListTile, 'Likes on my posts'));
      expect(repo.prefs.mutedTypes, contains('NEW_LIKE'));
    });

    testWidgets('admin profile from the account menu; logout asks first', (tester) async {
      await pumpApp(tester, testAdmin);
      await openProfile(tester);

      expect(find.text('@boss · Administrator'), findsOneWidget);
      expect(find.text('Saved posts'), findsNothing);
      await tap(tester, find.text('Log out'));
      await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Log out')));
      expect(find.widgetWithText(OutlinedButton, 'Create account'), findsOneWidget);
    });
  });
}
