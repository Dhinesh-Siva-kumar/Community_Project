import 'package:dio/dio.dart';

import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/json_utils.dart';
import '../models/home_dtos.dart';

/// HTTP wrapper for the Home page widgets. Throws `ApiException`.
class HomeRemoteDataSource {
  HomeRemoteDataSource(this._dio);

  final Dio _dio;

  Future<UserActivityStatsDto> activityStats() => guardApi(() async {
        final res = await _dio.get<Object?>(ApiEndpoints.usersDashboard);
        return UserActivityStatsDto.fromJson(jsonObject(res.data));
      });

  Future<List<JobDto>> jobs({required int limit}) => guardApi(() async {
        final res = await _dio.get<Object?>(
          ApiEndpoints.jobs,
          queryParameters: {'limit': limit, 'sortBy': 'newest'},
        );
        return parseDataList(res.data, JobDto.fromJson);
      });

  Future<List<CommunitySuggestionDto>> suggestedCommunities({required int limit}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(
          ApiEndpoints.communitiesSuggested,
          queryParameters: {'limit': limit},
        );
        return parseList(res.data, CommunitySuggestionDto.fromJson);
      });

  Future<void> joinCommunity(String id) => guardApi(() async {
        await _dio.post<Object?>(ApiEndpoints.communityJoin(id));
      });

  Future<List<EventDto>> upcomingEvents({String? country, required int limit}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(
          ApiEndpoints.events,
          queryParameters: {
            'status': 'upcoming',
            'country': ?country,
            'limit': limit,
            'sortBy': 'eventDate',
            'sortDir': 'asc',
          },
        );
        return parseDataList(res.data, EventDto.fromJson);
      });

  Future<List<BusinessDto>> businesses({required int limit}) => guardApi(() async {
        final res = await _dio.get<Object?>(
          ApiEndpoints.business,
          queryParameters: {'limit': limit, 'sortBy': 'joined'},
        );
        return parseDataList(res.data, BusinessDto.fromJson);
      });
}
