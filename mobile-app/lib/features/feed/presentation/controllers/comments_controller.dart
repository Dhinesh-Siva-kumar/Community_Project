import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/feed_repository_impl.dart';
import '../../domain/entities/post.dart';
import 'feed_controller.dart';

/// Comments of one post, loaded when its comment panel is first opened.
class CommentsController extends AsyncNotifier<List<PostComment>> {
  CommentsController(this.postId);

  final String postId;

  /// Same client-side limit as the web comment box.
  static const maxLength = 500;

  @override
  Future<List<PostComment>> build() => ref.watch(feedRepositoryProvider).getComments(postId);

  /// Posts [text] and shows it at the top. Throws `ApiException`.
  Future<void> add(String text) async {
    final content = text.trim();
    if (content.isEmpty || content.length > maxLength) return;

    final comment = await ref.read(feedRepositoryProvider).addComment(postId, content);
    if (!ref.mounted) return;
    state = AsyncData([comment, ...?state.value]);
    ref.read(feedControllerProvider.notifier).incrementCommentCount(postId);
  }
}

final postCommentsProvider = AsyncNotifierProvider.autoDispose
    .family<CommentsController, List<PostComment>, String>(CommentsController.new);
