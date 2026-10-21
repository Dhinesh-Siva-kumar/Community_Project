import '../../../core/network/json_utils.dart';
import '../../community/domain/entities/community.dart';
import 'listing.dart';

/// Filters for a listings page. [filters] are extra query parameters
/// (e.g. `jobType`, `categoryId`, `status`, `eventMode`).
class ListingQuery {
  const ListingQuery({
    this.scope = ListingScope.all,
    this.search = '',
    this.filters = const {},
  });

  final ListingScope scope;
  final String search;
  final Map<String, String> filters;

  ListingQuery copyWith({ListingScope? scope, String? search, Map<String, String>? filters}) =>
      ListingQuery(
        scope: scope ?? this.scope,
        search: search ?? this.search,
        filters: filters ?? this.filters,
      );
}

/// Jobs, businesses and events. Every method throws `ApiException`.
abstract interface class ListingsRepository {
  Future<Paged<Listing>> list(ListingKind kind, ListingQuery query, {int page = 1});

  Future<Job> job(String id);
  Future<Business> business(String id);
  Future<Event> event(String id);

  /// Up to 6 events like [id] (same category, then same country, then any).
  Future<List<Event>> relatedEvents(String id);

  Future<void> setSaved(ListingKind kind, String id, bool saved);

  /// "I'm interested" on a job (notifies the poster).
  Future<void> setJobInterest(String id, bool interested);

  /// Business / event categories; admins pass `activeOnly: false`.
  Future<List<ListingCategory>> categories(ListingKind kind, {bool activeOnly = true});

  /// Admin: create (no [id]) or update a category.
  Future<void> saveCategory(ListingKind kind, Map<String, Object?> body, {String? id});

  /// Admin: delete a business category (events have no delete).
  Future<void> deleteCategory(ListingKind kind, String id);

  /// Creates (no [id]) or updates a listing. [fields] use the backend's
  /// camelCase names; [files] maps multipart field names (`logo`, `images`,
  /// `menuImages`) to picked images. New items go to admin review.
  Future<Listing> save(
    ListingKind kind,
    Map<String, Object?> fields, {
    String? id,
    Map<String, List<PickedImage>> files = const {},
  });

  Future<void> delete(ListingKind kind, String id);
}
