import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/features/home/data/datasources/home_remote_data_source.dart';
import 'package:tamilya/features/home/data/repositories/home_repository_impl.dart';

import '../../../helpers/api_harness.dart';
import '../../../helpers/fixtures.dart';

void main() {
  late ApiHarness api;
  late HomeRepositoryImpl repo;

  setUpAll(() => registerFallbackValue(RequestOptions()));

  setUp(() async {
    api = ApiHarness();
    await api.signIn();
    repo = HomeRepositoryImpl(HomeRemoteDataSource(api.dio));
  });

  test('activity stats', () async {
    api.on('GET /users/dashboard', [(200, userStatsJson)]);
    final s = await repo.getActivityStats();
    expect(s.joinedCommunities, 3);
    expect(s.userJobs, 4);
  });

  test('latest jobs: newest first, salary and location text', () async {
    api.on('GET /jobs', [
      (200, paged([
        {'id': 'j1', 'title': 'Driver', 'companyName': 'Raja Travels', 'workMode': 'On-site',
          'salaryMin': 20000, 'salaryMax': 30000, 'salaryCurrency': 'INR', 'salaryHidden': false,
          'city': 'Chennai', 'country': 'India', 'createdAt': '2026-10-07T10:00:00.000Z'},
        {'id': 'j2', 'title': 'Cook', 'salaryMin': 1000, 'salaryHidden': true, 'city': null},
      ])),
    ]);

    final jobs = await repo.getLatestJobs();

    expect(api.request('GET /jobs').queryParameters, {'limit': 4, 'sortBy': 'newest'});
    expect(jobs.first.salaryText, '20,000 – 30,000 INR');
    expect(jobs.first.locationText, 'Chennai, India');
    expect(jobs.last.salaryText, isNull);
    expect(jobs.last.locationText, isNull);
  });

  test('suggested communities: bare snake_case array', () async {
    api.on('GET /communities/suggested', [
      (200, [
        {'id': 'c9', 'name': 'Tamil Coders', 'image': '/uploads/c9.png', 'category_name': 'Technology',
          '_count': {'members': 12, 'posts': 3}, 'is_joined': false},
      ]),
    ]);
    api.on('POST /communities/c9/join', [(201, {'message': 'Joined'})]);

    final list = await repo.getSuggestedCommunities();
    expect(list.single.categoryName, 'Technology');
    expect(list.single.memberCount, 12);
    expect(api.request('GET /communities/suggested').queryParameters['limit'], 3);

    await repo.joinCommunity('c9');
    expect(api.requests.last.path, '/communities/c9/join');
  });

  test('upcoming events send country only when known', () async {
    api.on('GET /events', [
      (200, paged([
        {'id': 'e1', 'title': 'Pongal Meetup', 'eventDate': '2026-10-12', 'eventMode': 'Online',
          'eventCategory': 'Cultural', 'images': ['/uploads/e1.png']},
      ])),
    ]);

    final events = await repo.getUpcomingEvents(country: 'India');
    expect(api.requests.last.queryParameters, {
      'status': 'upcoming',
      'country': 'India',
      'limit': 3,
      'sortBy': 'eventDate',
      'sortDir': 'asc',
    });
    final e = events.single;
    expect(e.eventDate, DateTime(2026, 10, 12));
    expect(e.isOnline, isTrue);
    expect(e.placeText, 'Online');
    expect(e.image, '/uploads/e1.png');

    await repo.getUpcomingEvents(country: '  ');
    expect(api.requests.last.queryParameters.containsKey('country'), isFalse);
  });

  test('featured businesses use the category name and city', () async {
    api.on('GET /business', [
      (200, paged([
        {'id': 'b1', 'name': 'Anna Stores', 'logo': null, 'city': 'Madurai', 'cityName': null,
          'category': {'id': 'k1', 'name': 'Grocery', 'icon': null}},
      ])),
    ]);

    final b = (await repo.getFeaturedBusinesses()).single;
    expect(api.request('GET /business').queryParameters, {'limit': 3, 'sortBy': 'joined'});
    expect(b.subtitle, 'Grocery · Madurai');
  });
}
