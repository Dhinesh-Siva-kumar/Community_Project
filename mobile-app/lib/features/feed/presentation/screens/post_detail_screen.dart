import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/async_section.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../data/repositories/feed_repository_impl.dart';
import '../../domain/entities/post.dart';
import '../../domain/repositories/feed_repository.dart';
import '../controllers/post_actions.dart';
import '../widgets/post_card.dart';

/// A single post (opened from a notification), with like/save/comments.
class PostDetailController extends AsyncNotifier<Post> with PostListMutations {
  PostDetailController(this.postId);

  final String postId;

  @override
  FeedRepository get postRepository => ref.read(feedRepositoryProvider);

  @override
  Future<Post> build() => ref.watch(feedRepositoryProvider).getPost(postId);

  @override
  List<Post>? get currentPosts => [?state.value];

  @override
  void replacePost(String id, Post Function(Post) update) {
    final post = state.value;
    if (post != null && post.id == id && ref.mounted) state = AsyncData(update(post));
  }
}

final postDetailProvider = AsyncNotifierProvider.autoDispose
    .family<PostDetailController, Post, String>(PostDetailController.new);

class PostDetailScreen extends ConsumerWidget {
  const PostDetailScreen({super.key, required this.postId});

  final String postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final post = ref.watch(postDetailProvider(postId));
    return Scaffold(
      appBar: AppBar(title: Text(post.value?.communityName ?? 'Post')),
      body: SafeArea(
        child: post.hasValue
            ? ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  PostCard(
                    post: post.requireValue,
                    actions: ref.read(postDetailProvider(postId).notifier),
                    initiallyShowComments: true,
                  ),
                ],
              )
            : post.hasError
                ? ErrorView(
                    message: AsyncSection.errorMessage(post.error),
                    onRetry: () => ref.invalidate(postDetailProvider(postId)),
                  )
                : const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}
