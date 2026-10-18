import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../feed/presentation/controllers/feed_controller.dart';
import '../../../notifications/presentation/notifications_providers.dart';
import '../../data/repositories/home_repository_impl.dart';
import '../../domain/entities/home_entities.dart';

// Home data is auto-disposed: it lives exactly as long as the Home tab, so a
// new sign-in never sees the previous user's numbers.

final userActivityStatsProvider = FutureProvider.autoDispose<UserActivityStats>(
  (ref) => ref.watch(homeRepositoryProvider).getActivityStats(),
);

final latestJobsProvider = FutureProvider.autoDispose<List<JobSummary>>(
  (ref) => ref.watch(homeRepositoryProvider).getLatestJobs(),
);

final upcomingEventsProvider = FutureProvider.autoDispose<List<EventSummary>>((ref) {
  final country = ref.watch(currentUserProvider.select((u) => u?.country));
  return ref.watch(homeRepositoryProvider).getUpcomingEvents(country: country);
});

final featuredBusinessesProvider = FutureProvider.autoDispose<List<BusinessSummary>>(
  (ref) => ref.watch(homeRepositoryProvider).getFeaturedBusinesses(),
);

class SuggestedCommunitiesController extends AsyncNotifier<List<CommunitySuggestion>> {
  @override
  Future<List<CommunitySuggestion>> build() =>
      ref.watch(homeRepositoryProvider).getSuggestedCommunities();

  /// Joins [communityId] and drops it from the suggestions. Throws `ApiException`.
  Future<void> join(String communityId) async {
    await ref.read(homeRepositoryProvider).joinCommunity(communityId);
    if (!ref.mounted) return;
    state = AsyncData([
      for (final c in state.value ?? const <CommunitySuggestion>[])
        if (c.id != communityId) c,
    ]);
    // A new community means new counts and new posts in the stream.
    ref
      ..invalidate(userActivityStatsProvider)
      ..invalidate(feedControllerProvider);
  }
}

final suggestedCommunitiesProvider = AsyncNotifierProvider.autoDispose<
    SuggestedCommunitiesController, List<CommunitySuggestion>>(SuggestedCommunitiesController.new);

/// Pull-to-refresh for the whole Home tab. Never throws — each section shows
/// its own error.
Future<void> refreshUserHome(WidgetRef ref) async {
  ref.invalidate(unreadNotificationCountProvider);
  await Future.wait<void>([
    ref.read(feedControllerProvider.notifier).refresh(),
    ref.refresh(userActivityStatsProvider.future).then<void>((_) {}, onError: (_) {}),
    ref.refresh(latestJobsProvider.future).then<void>((_) {}, onError: (_) {}),
    ref.refresh(suggestedCommunitiesProvider.future).then<void>((_) {}, onError: (_) {}),
    ref.refresh(upcomingEventsProvider.future).then<void>((_) {}, onError: (_) {}),
    ref.refresh(featuredBusinessesProvider.future).then<void>((_) {}, onError: (_) {}),
  ]);
}
