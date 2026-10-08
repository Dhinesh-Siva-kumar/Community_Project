import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../domain/entities/home_entities.dart';
import '../../domain/repositories/home_repository.dart';
import '../datasources/home_remote_data_source.dart';

class HomeRepositoryImpl implements HomeRepository {
  HomeRepositoryImpl(this._remote);

  final HomeRemoteDataSource _remote;

  @override
  Future<UserActivityStats> getActivityStats() async =>
      (await _remote.activityStats()).toEntity();

  @override
  Future<List<JobSummary>> getLatestJobs({int limit = 4}) async =>
      (await _remote.jobs(limit: limit)).map((d) => d.toEntity()).toList();

  @override
  Future<List<CommunitySuggestion>> getSuggestedCommunities({int limit = 3}) async =>
      (await _remote.suggestedCommunities(limit: limit)).map((d) => d.toEntity()).toList();

  @override
  Future<void> joinCommunity(String communityId) => _remote.joinCommunity(communityId);

  @override
  Future<List<EventSummary>> getUpcomingEvents({String? country, int limit = 3}) async {
    final c = country?.trim();
    final dtos = await _remote.upcomingEvents(
      country: (c == null || c.isEmpty) ? null : c,
      limit: limit,
    );
    return dtos.map((d) => d.toEntity()).toList();
  }

  @override
  Future<List<BusinessSummary>> getFeaturedBusinesses({int limit = 3}) async =>
      (await _remote.businesses(limit: limit)).map((d) => d.toEntity()).toList();
}

final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  return HomeRepositoryImpl(HomeRemoteDataSource(ref.watch(dioProvider)));
});
