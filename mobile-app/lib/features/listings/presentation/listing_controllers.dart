import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/json_utils.dart';
import '../../../core/widgets/paged_list.dart';
import '../../home/presentation/controllers/home_providers.dart';
import '../data/listings_repository_impl.dart';
import '../domain/listing.dart';
import '../domain/listings_repository.dart';

/// Default filters per module (same defaults as the web pages).
Map<String, String> defaultFilters(ListingKind kind) => switch (kind) {
      ListingKind.jobs => const {'sortBy': 'newest'},
      ListingKind.business => const {'sortBy': 'joined', 'sortDir': 'desc'},
      ListingKind.events => const {'status': 'upcoming', 'sortBy': 'eventDate', 'sortDir': 'asc'},
    };

/// Search / scope / filters of one module's list. Kept while the app runs so
/// switching tabs doesn't reset what the user chose.
class ListingQueryController extends Notifier<ListingQuery> {
  ListingQueryController(this.kind);

  final ListingKind kind;

  @override
  ListingQuery build() => ListingQuery(filters: defaultFilters(kind));

  void setScope(ListingScope scope) => state = state.copyWith(scope: scope);

  void setSearch(String search) => state = state.copyWith(search: search.trim());

  /// Sets (or with null removes) one filter.
  void setFilter(String key, String? value) {
    final next = Map.of(state.filters);
    value == null ? next.remove(key) : next[key] = value;
    state = state.copyWith(filters: next);
  }
}

final listingQueryProvider = NotifierProvider.family<ListingQueryController, ListingQuery,
    ListingKind>(ListingQueryController.new);

/// Keeps every open view of a listing in sync after save / interest changes.
void _syncListing(Ref ref, Listing updated, ListingKind kind) {
  if (ref.exists(listingListProvider(kind))) {
    ref.read(listingListProvider(kind).notifier).replace(updated);
  }
}

class ListingListController extends PagedController<Listing> {
  ListingListController(this.kind);

  final ListingKind kind;
  late ListingQuery _query;

  @override
  Future<Paged<Listing>> build() {
    _query = ref.watch(listingQueryProvider(kind));
    return fetchPage(1);
  }

  @override
  Future<Paged<Listing>> fetchPage(int page) =>
      ref.read(listingsRepositoryProvider).list(kind, _query, page: page);

  void replace(Listing updated) {
    updateItems((items) {
      // Unsaving from the Saved list removes it there.
      if (_query.scope == ListingScope.saved && !updated.isSaved) {
        return [for (final l in items) if (l.id != updated.id) l];
      }
      return [for (final l in items) l.id == updated.id ? updated : l];
    });
  }

  /// Optimistic save toggle. Throws `ApiException` after rolling back.
  Future<void> toggleSave(Listing item) async {
    final next = item.withSaved(!item.isSaved);
    updateItems((items) => [for (final l in items) l.id == item.id ? next : l]);
    try {
      await ref.read(listingsRepositoryProvider).setSaved(kind, item.id, next.isSaved);
      replace(next);
    } catch (_) {
      updateItems((items) => [for (final l in items) l.id == item.id ? item : l]);
      rethrow;
    }
  }
}

final listingListProvider = AsyncNotifierProvider.autoDispose
    .family<ListingListController, Paged<Listing>, ListingKind>(ListingListController.new);

final listingCategoriesProvider = FutureProvider.autoDispose
    .family<List<ListingCategory>, ListingKind>(
  (ref, kind) => ref.watch(listingsRepositoryProvider).categories(kind),
);

/// One job / business / event on its detail page.
typedef ListingRef = ({ListingKind kind, String id});

class ListingDetailController extends AsyncNotifier<Listing> {
  ListingDetailController(this.target);

  final ListingRef target;

  ListingsRepository get _repo => ref.read(listingsRepositoryProvider);

  @override
  Future<Listing> build() {
    final repo = ref.watch(listingsRepositoryProvider);
    return switch (target.kind) {
      ListingKind.jobs => repo.job(target.id),
      ListingKind.business => repo.business(target.id),
      ListingKind.events => repo.event(target.id),
    };
  }

  void _set(Listing l) {
    if (!ref.mounted) return;
    state = AsyncData(l);
    _syncListing(ref, l, target.kind);
  }

  /// Optimistic. Throws `ApiException` after rolling back.
  Future<void> toggleSave() async {
    final before = state.value;
    if (before == null) return;
    _set(before.withSaved(!before.isSaved));
    try {
      await _repo.setSaved(target.kind, target.id, !before.isSaved);
      if (target.kind == ListingKind.jobs) ref.invalidate(latestJobsProvider);
    } catch (_) {
      _set(before);
      rethrow;
    }
  }

  /// Jobs only: "I'm interested". Optimistic; throws after rolling back.
  Future<void> toggleInterest() async {
    final before = state.value;
    if (before is! Job) return;
    _set(before.copyWith(isInterested: !before.isInterested));
    try {
      await _repo.setJobInterest(target.id, !before.isInterested);
    } catch (_) {
      _set(before);
      rethrow;
    }
  }
}

final relatedEventsProvider = FutureProvider.autoDispose.family<List<Event>, String>(
  (ref, id) => ref.watch(listingsRepositoryProvider).relatedEvents(id),
);

final listingDetailProvider = AsyncNotifierProvider.autoDispose
    .family<ListingDetailController, Listing, ListingRef>(ListingDetailController.new);
