import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/core/network/api_exception.dart';
import 'package:tamilya/features/listings/data/listings_repository_impl.dart';
import 'package:tamilya/features/listings/domain/listing.dart';
import 'package:tamilya/features/listings/domain/listings_repository.dart';

import '../../helpers/api_harness.dart';
import '../../helpers/fixtures.dart';

void main() {
  late ApiHarness api;
  late ListingsRepositoryImpl repo;

  setUpAll(() => registerFallbackValue(RequestOptions()));

  setUp(() async {
    api = ApiHarness();
    await api.signIn();
    repo = ListingsRepositoryImpl(api.dio);
  });

  test('scope picks the endpoint; search and filters become query params', () async {
    api
      ..on('GET /jobs', [(200, paged([]))])
      ..on('GET /jobs/saved', [(200, paged([]))])
      ..on('GET /events/mine', [(200, paged([]))]);

    await repo.list(ListingKind.jobs, const ListingQuery(search: ' driver ', filters: {'jobType': 'Full-time'}));
    expect(api.requests.last.queryParameters, {'page': 1, 'limit': 10, 'search': 'driver', 'jobType': 'Full-time'});

    await repo.list(ListingKind.jobs, const ListingQuery(scope: ListingScope.saved), page: 2);
    expect(api.requests.last.path, '/jobs/saved');
    expect(api.requests.last.queryParameters['page'], 2);

    await repo.list(ListingKind.events, const ListingQuery(scope: ListingScope.mine));
    expect(api.requests.last.path, '/events/mine');
  });

  test('job shape', () async {
    api.on('GET /jobs/j1', [
      (200, {
        'id': 'j1', 'title': 'Driver', 'companyName': 'Raja', 'companyLogo': '/uploads/l.png',
        'jobType': 'Full-time', 'workMode': 'On-site', 'city': 'Chennai', 'state': null, 'country': 'India',
        'salaryMin': 20000, 'salaryMax': 30000, 'salaryCurrency': 'INR', 'salaryType': 'Monthly',
        'salaryHidden': false, 'expMin': 1, 'expMax': null, 'skills': ['Driving', ''],
        'workingDays': ['Mon', 'Tue'], 'responsibilities': 'Deliver', 'applicationDeadline': '2026-10-20',
        'isExpired': false, 'isClosingSoon': true, 'isSaved': true, 'isInterested': false,
        'status': 'APPROVED', 'contactEmail': null,
        'user': {'id': 'u1', 'userName': 'raja', 'displayName': 'Raja K', 'avatar': null},
        'createdAt': '2026-10-07T10:00:00.000Z',
      }),
    ]);

    final j = await repo.job('j1');
    expect(j.salaryText, '20,000 – 30,000 INR / Monthly');
    expect(j.experienceText, '1+ yrs');
    expect(j.locationText, 'Chennai, India');
    expect(j.skills, ['Driving']);
    expect(j.isClosingSoon, isTrue);
    expect(j.isSaved, isTrue);
    expect(j.postedBy, 'Raja K');
    expect(j.applicationDeadline, DateTime(2026, 10, 20));
  });

  test('business shape: master geo names, category, hours JSON', () async {
    api.on('GET /business/b1', [
      (200, {
        'id': 'b1', 'name': 'Anna Stores', 'city': 'old-city', 'cityName': 'Madurai', 'countryName': 'India',
        'category': {'id': 'k1', 'name': 'Grocery', 'icon': null}, 'phone': '+91 98000 00000',
        'latitude': '9.92', 'longitude': 78.12, 'images': ['/uploads/a.png'], 'menuImages': [],
        'openingHoursJson': {
          'mode': 'PER_DAY',
          'days': {'MON': {'open': '09:00', 'close': '21:00'}, 'SUN': {'is24h': true}},
        },
        'isSaved': false, 'status': 'APPROVED',
      }),
    ]);

    final b = await repo.business('b1');
    expect(b.city, 'Madurai');
    expect(b.categoryName, 'Grocery');
    expect(b.latitude, 9.92);
    expect(b.hours['MON']!.text, '09:00 – 21:00');
    expect(b.hours['SUN']!.text, 'Open 24 hours');
    expect(b.hours.containsKey('TUE'), isFalse);
  });

  test('event shape: HH:mm times and online place', () async {
    api.on('GET /events/e1', [
      (200, {
        'id': 'e1', 'title': 'Pongal', 'eventDate': '2026-10-12', 'eventTime': '18:00:00',
        'eventEndTime': '21:30', 'eventMode': 'Online', 'eventCategory': 'Cultural',
        'images': [], 'locationLink': 'https://meet.x', 'status': 'REJECTED', 'rejectionReason': 'Spam',
      }),
    ]);

    final e = await repo.event('e1');
    expect(e.eventTime, '18:00');
    expect(e.whenText, 'Mon, 12 Oct 2026 · 18:00 – 21:30');
    expect(e.placeText, 'Online');
    expect(e.status, 'REJECTED');
    expect(e.rejectionReason, 'Spam');
  });

  test('save / interest toggles treat "already" responses as success', () async {
    api
      ..on('POST /business/b1/save', [(409, {'statusCode': 409, 'message': 'Already saved'})])
      ..on('DELETE /events/e1/save', [(404, {'statusCode': 404, 'message': 'Not saved'})])
      ..on('POST /jobs/j1/interest', [(201, {'message': 'Interest recorded successfully'})])
      ..on('DELETE /jobs/j1/save', [(500, {'statusCode': 500, 'message': 'boom'})]);

    await repo.setSaved(ListingKind.business, 'b1', true);
    await repo.setSaved(ListingKind.events, 'e1', false);
    await repo.setJobInterest('j1', true);
    await expectLater(repo.setSaved(ListingKind.jobs, 'j1', false), throwsA(isA<ApiException>()));
  });

  test('categories', () async {
    api.on('GET /business/categories', [
      (200, [
        {'id': 'k1', 'name': 'Grocery', '_count': {'businesses': 4}},
      ]),
    ]);

    final cats = await repo.categories(ListingKind.business);
    expect(api.requests.last.queryParameters, {'activeOnly': 'true'});
    expect(cats.single.name, 'Grocery');
    expect(cats.single.count, 4);
  });
}
