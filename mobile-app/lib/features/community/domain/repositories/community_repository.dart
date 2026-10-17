import '../../../../core/network/json_utils.dart';
import '../../../feed/domain/entities/post.dart';
import '../entities/community.dart';

/// Everything the create / edit community form sends. The backend resets
/// omitted flags on update, so the full set is always sent.
class CommunityInput {
  const CommunityInput({
    required this.name,
    required this.description,
    required this.country,
    required this.countryId,
    required this.isPrivate,
    this.image,
    this.interestIds = const [],
    this.rules = const [],
    this.modes = const ['ENQUIRE'],
    this.isHub = false,
    this.isDefault = false,
  });

  final String name, description, country;
  final int countryId;
  final bool isPrivate;

  /// `/uploads/...` path from `POST /upload`.
  final String? image;
  final List<int> interestIds;
  final List<String> rules;
  final List<String> modes;

  /// Admin-only: a country Hub community / a default (auto-join) community.
  final bool isHub;
  final bool isDefault;

  Map<String, Object?> toJson() => {
        'name': name.trim(),
        'description': description.trim(),
        'image': ?image,
        'interest_ids': isHub ? <int>[] : interestIds,
        'no_category': !isHub && interestIds.isEmpty,
        'country': country,
        'country_id': countryId,
        'is_private': isHub || isPrivate,
        'is_global': !(isHub || isPrivate),
        'is_default': isHub || isDefault,
        'community_modes': modes,
        'community_type': isHub ? 'HUB' : 'INDIVIDUAL',
        'rules': [for (final r in rules) if (r.trim().isNotEmpty) r.trim()],
      };
}

/// Communities the user can browse and take part in. Every method throws
/// `ApiException`.
abstract interface class CommunityRepository {
  /// Approved communities visible to the user; [joinedOnly] limits to theirs.
  /// [filters]: extra query params (`sortBy`, `visibility`, `countryIds`, `stateId`, `cityId`).
  Future<Paged<Community>> list({
    int page = 1,
    String? search,
    bool joinedOnly = false,
    Map<String, String> filters = const {},
  });

  Future<Community> getCommunity(String id);

  Future<Paged<CommunityMember>> members(String communityId, {int page = 1});

  Future<void> join(String communityId);
  Future<void> leave(String communityId);

  /// Approved posts in the community, newest first.
  Future<Paged<Post>> communityPosts(String communityId, {int page = 1});

  /// The caller's own posts in the community, any status.
  /// The user's own posts in every status. Null [communityId] = all
  /// communities; [status] filters (`PENDING`, `APPROVED`, `NEEDS_INFO`, `REJECTED`).
  Future<Paged<Post>> myPosts(String? communityId, {int page = 1, String? status});

  /// Communities the user created, any status (PENDING, NEEDS_INFO, …).
  Future<Paged<Community>> myCommunities({int page = 1});

  /// Creates a community (pending admin approval for non-admins).
  Future<Community> createCommunity(CommunityInput input);

  Future<Community> updateCommunity(String id, CommunityInput input);

  Future<void> deleteCommunity(String id);

  /// Creates a post (pending admin approval for non-admins).
  Future<Post> createPost({
    required String communityId,
    required String content,
    required PostType type,
    List<PickedImage> images = const [],
    PickedVideo? video,
  });

  /// Edits the caller's post. [keepImages] are existing paths to keep;
  /// [keepVideo] is the existing video path to keep (null clears it).
  /// A rejected / needs-info post goes back to pending review.
  Future<Post> updatePost(
    String postId, {
    required String content,
    required PostType type,
    List<String> keepImages = const [],
    List<PickedImage> newImages = const [],
    String? keepVideo,
    PickedVideo? newVideo,
  });
}
