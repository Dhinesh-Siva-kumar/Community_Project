import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/feed_repository_impl.dart';
import '../../domain/entities/post.dart';

/// Comments of one post, loaded when its comment panel is first opened.
class CommentsController extends AsyncNotifier<List<PostComment>> {
  CommentsController(this.postId);

  final String postId;

  /// Same client-side limit as the web comment box.
  static const maxLength = 500;

  @override
  Future<List<PostComment>> build() => ref.watch(feedRepositoryProvider).getComments(postId);

  /// Posts [text] and shows it at the top. Returns false when there was
  /// nothing to send. Throws `ApiException`.
  Future<bool> add(String text) async {
    final content = text.trim();
    if (content.isEmpty || content.length > maxLength) return false;

    final comment = await ref.read(feedRepositoryProvider).addComment(postId, content);
    if (ref.mounted) state = AsyncData([comment, ...?state.value]);
    return true;
  }

  /// Throws `ApiException`.
  Future<void> delete(String commentId) async {
    await ref.read(feedRepositoryProvider).deleteComment(commentId);
    if (ref.mounted) state = AsyncData([for (final c in state.value ?? const <PostComment>[]) if (c.id != commentId) c]);
  }
}

final postCommentsProvider = AsyncNotifierProvider.autoDispose
    .family<CommentsController, List<PostComment>, String>(CommentsController.new);
