import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/core/network/json_utils.dart';
import 'package:tamilya/features/student_connect/data/admin_students_repository.dart';
import 'package:tamilya/features/student_connect/data/catalogue_repository.dart';

import 'helpers/api_harness.dart';
import 'helpers/fakes.dart';

class _FakeCatalogue extends CatalogueRepository {
  _FakeCatalogue() : super(Dio());

  final calls = <String>[];
  final links = <UniversityCourseLink>[(id: 1, courseId: 7, courseName: 'Computer Science', studyLevel: "Master's")];

  @override
  Future<Paged<CatalogueUniversity>> universities({int page = 1, String? search, int? countryId}) async => const Paged(items: [
        CatalogueUniversity(id: 3, name: 'University of Leeds', countryName: 'United Kingdom', courseCount: 1, studentCount: 4),
      ]);

  @override
  Future<Paged<CatalogueCourse>> courses({int page = 1, String? search, int limit = 20}) async => const Paged(items: [
        (id: 7, name: 'Computer Science', studentCount: 4),
        (id: 8, name: 'Nursing', studentCount: 0),
      ]);

  @override
  Future<void> saveCourse({int? id, required String name}) async => calls.add('course:${id ?? 'new'}:$name');

  @override
  Future<void> deleteCourse(int id) async => calls.add('delete-course:$id');

  @override
  Future<List<UniversityCourseLink>> universityCourses(int universityId) async => List.of(links);

  @override
  Future<void> linkCourse(int universityId, int courseId, String? studyLevel) async {
    calls.add('link:$universityId:$courseId:$studyLevel');
    links.add((id: 2, courseId: courseId, courseName: 'Nursing', studyLevel: studyLevel));
  }

  @override
  Future<void> unlinkCourse(int linkId) async => calls.add('unlink:$linkId');
}

void main() {
  setUpAll(() => registerFallbackValue(RequestOptions()));

  group('repository', () {
    late ApiHarness api;

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
    });

    test('student stats, filtered directory, detail and moderation thread', () async {
      final repo = AdminStudentsRepository(api.dio);
      api
        ..on('GET /student-connect/admin/stats', [
          (200, {
            'total': 5,
            'inactive': 1,
            'connections': 4,
            'chatThreads': null,
            'topCountries': [{'name': 'India', 'count': 3}],
            'studyLevels': [{'name': "Master's", 'count': 2}],
          }),
        ])
        ..on('GET /student-connect/admin/profiles', [(200, {'data': <Object>[], 'total': 0, 'page': 1, 'totalPages': 1})])
        ..on('GET /student-connect/admin/profiles/s1', [
          (200, {
            'userId': 's1',
            'firstName': 'Divya',
            'displayName': 'Divya R',
            'userName': 'divya',
            'status': 'verified',
            'verificationStatus': 'verified',
            'course': 'CS',
            'regionName': 'Yorkshire',
            'connectionsCount': 3,
            'reportsReceivedCount': 1,
            'verificationDocument': {'name': 'id.png', 'mimeType': 'image/png'},
          }),
        ])
        ..on('GET /student-connect/chat-threads/t1/messages/moderation', [
          (200, [
            {'id': 'm1', 'senderUserId': 's1', 'text': 'Hi', 'createdAt': '2026-10-01T10:00:00.000Z'},
          ]),
        ]);

      final st = await repo.stats();
      expect((st.total, st.inactive, st.connections, st.chatThreads), (5, 1, 4, null));
      expect(st.topCountries.single, (name: 'India', count: 3));

      await repo.profiles(search: 'div', filters: {'studyLevel': "Master's", 'active': 'false'});
      expect(api.requests.last.queryParameters,
          {'page': 1, 'limit': 20, 'search': 'div', 'studyLevel': "Master's", 'active': 'false'});

      final d = await repo.student('s1');
      expect((d.summary.name, d.userName, d.region, d.connections, d.reportsReceived), ('Divya R', 'divya', 'Yorkshire', 3, 1));
      expect((d.profile.verified, d.documentIsImage), (true, true));

      final m = (await repo.threadMessages('t1')).single;
      expect((m.senderUserId, m.text), ('s1', 'Hi'));
      expect(m.createdAt, isNotNull);
    });

    test('catalogue CRUD requests', () async {
      final repo = CatalogueRepository(api.dio);
      api
        ..on('GET /master-data/admin/universities', [
          (200, {
            'data': [
              {'id': 3, 'name': 'Leeds', 'countryId': 1, 'countryName': 'United Kingdom', 'cityName': 'Leeds', 'courseCount': 2, 'studentCount': 5},
            ],
            'total': 1,
            'page': 1,
            'totalPages': 1,
          }),
        ])
        ..on('POST /master-data/admin/universities', [(201, {'id': 4})])
        ..on('PATCH /master-data/admin/universities/3', [(200, {'id': 3})])
        ..on('GET /master-data/admin/universities/3/courses', [
          (200, {'data': [{'id': 9, 'courseId': 7, 'courseName': 'CS', 'studyLevel': null}]}),
        ])
        ..on('POST /master-data/admin/universities/3/courses', [(201, {'id': 10})])
        ..on('DELETE /master-data/admin/university-courses/9', [(200, {'success': true})])
        ..on('POST /master-data/admin/courses', [(201, {'id': 11})])
        ..on('DELETE /master-data/admin/courses/11', [(200, {'success': true})]);

      final u = (await repo.universities(search: 'lee')).items.single;
      expect((u.id, u.place, u.courseCount), (3, 'Leeds, United Kingdom', 2));
      await repo.saveUniversity(name: ' Bath ', countryId: 1);
      expect(ApiHarness.bodyOf(api.requests.last), {'name': 'Bath', 'countryId': 1, 'regionId': null, 'cityId': null});
      await repo.saveUniversity(id: 3, name: 'Leeds', countryId: 1, cityId: 5);
      expect(api.requests.last.method, 'PATCH');
      expect((await repo.universityCourses(3)).single, (id: 9, courseId: 7, courseName: 'CS', studyLevel: null));
      await repo.linkCourse(3, 7, 'PhD');
      expect(ApiHarness.bodyOf(api.requests.last), {'courseId': 7, 'studyLevel': 'PhD'});
      await repo.unlinkCourse(9);
      await repo.saveCourse(name: 'Law');
      expect(ApiHarness.bodyOf(api.requests.last), {'name': 'Law'});
      await repo.deleteCourse(11);
      expect(api.requests.last.method, 'DELETE');
    });
  });

  group('screens', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    Future<(FakeAdminStudentsRepository, _FakeCatalogue)> pump(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(800, 2000)
        ..devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final admin = FakeAdminStudentsRepository();
      final catalogue = _FakeCatalogue();
      await tester.pumpWidget(ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...signedInOverrides(testAdmin, adminStudents: admin),
          catalogueRepositoryProvider.overrideWithValue(catalogue),
        ],
        child: const TamilyaApp(),
      ));
      await tester.pumpAndSettle();
      return (admin, catalogue);
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> openStudents(WidgetTester tester) async {
      await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
      await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text('Students')));
    }

    testWidgets('directory filters, student detail, reported conversation', (tester) async {
      final (admin, _) = await pump(tester);
      await openStudents(tester);
      await tap(tester, find.widgetWithText(Tab, 'Students'));

      await tap(tester, find.byTooltip('Filters'));
      final sheet = find.byType(BottomSheet);
      await tap(tester, find.descendant(of: sheet, matching: find.widgetWithText(ChoiceChip, 'PhD')));
      await tap(tester, find.descendant(of: sheet, matching: find.widgetWithText(ChoiceChip, 'Not a mentor')));
      expect(admin.lastFilters, {'studyLevel': 'PhD', 'mentorStatus': 'none'});
      await tap(tester, find.descendant(of: sheet, matching: find.text('Show results')));

      await tap(tester, find.text('Divya'));
      expect(find.text('Student details'), findsOneWidget);
      expect(find.text('@divya'), findsOneWidget);
      expect(find.text('Reports received'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tap(tester, find.widgetWithText(Tab, 'Reports (1)'));
      await tap(tester, find.text('View conversation'));
      expect(find.text('Reported conversation'), findsOneWidget);
      expect(find.text('Hello there'), findsOneWidget);
      expect(find.text('Divya'), findsOneWidget); // reporter label
      expect(find.text('Anbu'), findsOneWidget); // reported student label
    });

    testWidgets('catalogue: add course, link a course to a university', (tester) async {
      final (_, catalogue) = await pump(tester);
      await openStudents(tester);
      await tap(tester, find.widgetWithText(Tab, 'Catalogue'));
      expect(find.text('University of Leeds'), findsOneWidget);

      await tap(tester, find.text('Courses'));
      expect(find.text('Nursing'), findsOneWidget);
      await tap(tester, find.byTooltip('Add course'));
      await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'Law');
      await tester.pump();
      await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Save')));
      expect(catalogue.calls.last, 'course:new:Law');

      await tap(tester, find.text('Universities'));
      await tap(tester, find.text('University of Leeds'));
      expect(find.text('Computer Science'), findsOneWidget);
      await tap(tester, find.text('Add course'));
      await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Nursing')));
      await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(ChoiceChip, 'PhD')));
      await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Add')));
      expect(catalogue.calls.last, 'link:3:8:PhD');
      expect(find.text('Nursing'), findsOneWidget);
    });
  });
}
