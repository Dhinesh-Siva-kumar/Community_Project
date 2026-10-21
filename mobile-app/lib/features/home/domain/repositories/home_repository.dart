import '../entities/home_entities.dart';

/// Data for the signed-in user's Home page. Every method throws `ApiException`.
abstract interface class HomeRepository {
  Future<UserActivityStats> getActivityStats();

  /// Newest approved jobs.
  Future<List<JobSummary>> getLatestJobs({int limit = 4});

  /// Communities the user hasn't joined, ranked by the backend.
  Future<List<CommunitySuggestion>> getSuggestedCommunities({int limit = 3});
  Future<void> joinCommunity(String communityId);

  /// Soonest upcoming events, optionally limited to [country].
  Future<List<EventSummary>> getUpcomingEvents({String? country, int limit = 3});

  /// Most recently joined businesses.
  Future<List<BusinessSummary>> getFeaturedBusinesses({int limit = 3});
}
