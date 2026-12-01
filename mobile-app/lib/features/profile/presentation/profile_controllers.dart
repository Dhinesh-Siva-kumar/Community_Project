import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/json_utils.dart';
import '../../../core/widgets/paged_list.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../community/domain/entities/community.dart';
import '../../feed/data/repositories/feed_repository_impl.dart';
import '../../feed/domain/entities/post.dart';
import '../../feed/domain/repositories/feed_repository.dart';
import '../../feed/presentation/controllers/post_actions.dart';
import '../data/profile_repository_impl.dart';
import '../domain/profile.dart';

class ProfileController extends AsyncNotifier<UserProfile> {
  @override
  Future<UserProfile> build() => ref.watch(profileRepositoryProvider).getProfile();

  /// Saves edits and keeps the session user (app bar avatar, greeting) in
  /// sync. Throws `ApiException`.
  Future<void> save(ProfileUpdate update, {PickedImage? avatar}) async {
    final p = await ref.read(profileRepositoryProvider).updateProfile(update, avatar: avatar);
    if (!ref.mounted) return;
    state = AsyncData(p);
    final user = ref.read(currentUserProvider);
    if (user != null) {
      ref.read(authControllerProvider.notifier).updateUser(
            user.copyWith(displayName: p.displayName, avatar: p.avatar, email: p.email),
          );
    }
  }

  /// Optimistic; throws `ApiException` after rolling back.
  Future<void> setChatAllowed(bool value) async {
    final before = state.value;
    if (before == null) return;
    state = AsyncData(before.copyWithChatAllowed(value));
    try {
      await ref.read(profileRepositoryProvider).setChatAllowed(value);
    } catch (_) {
      if (ref.mounted) state = AsyncData(before);
      rethrow;
    }
  }

  /// Optimistic; throws `ApiException` after rolling back.
  Future<void> setShowPresence(bool value) async {
    final before = state.value;
    if (before == null) return;
    state = AsyncData(before.copyWithShowPresence(value));
    try {
      await ref.read(profileRepositoryProvider).setShowPresence(value);
    } catch (_) {
      if (ref.mounted) state = AsyncData(before);
      rethrow;
    }
  }
}

final profileProvider =
    AsyncNotifierProvider.autoDispose<ProfileController, UserProfile>(ProfileController.new);

/// Posts the user bookmarked; unsaving removes them from this list.
class SavedPostsController extends PagedController<Post> with PostListMutations {
  @override
  FeedRepository get postRepository => ref.read(feedRepositoryProvider);

  @override
  Future<Paged<Post>> fetchPage(int page) => ref.read(profileRepositoryProvider).savedPosts(page: page);

  @override
  List<Post>? get currentPosts => state.value?.items;

  @override
  void replacePost(String postId, Post Function(Post) update) => updateItems((items) => [
        for (final p in items)
          if (p.id != postId) p else if (update(p).isSaved) update(p),
      ]);
}

final savedPostsProvider =
    AsyncNotifierProvider.autoDispose<SavedPostsController, Paged<Post>>(SavedPostsController.new);

class PreferencesController extends AsyncNotifier<NotificationPreferences> {
  @override
  Future<NotificationPreferences> build() => ref.watch(profileRepositoryProvider).getPreferences();

  /// Optimistic; throws `ApiException` after rolling back.
  Future<void> apply(NotificationPreferences next) async {
    final before = state.value;
    state = AsyncData(next);
    try {
      final saved = await ref.read(profileRepositoryProvider).setPreferences(next);
      if (ref.mounted) state = AsyncData(saved);
    } catch (_) {
      if (before != null && ref.mounted) state = AsyncData(before);
      rethrow;
    }
  }
}

final preferencesProvider = AsyncNotifierProvider.autoDispose<PreferencesController,
    NotificationPreferences>(PreferencesController.new);
