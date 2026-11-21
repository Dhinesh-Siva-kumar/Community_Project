import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../community/data/community_socket.dart';
import '../../data/repositories/feed_repository_impl.dart';
import '../../domain/entities/post.dart';

/// Comments of one post, loaded when its comment panel is first opened.
class CommentsController extends AsyncNotifier<List<PostComment>> {
  CommentsController(this.postId);

  final String postId;

  /// Same client-side limit as the web comment box.
  static const maxLength = 500;

  /// Joins the post's live room while the comment panel is open (see `CommunitySocket`).
  @override
  Future<List<PostComment>> build() {
    final socket = ref.read(communitySocketProvider);
    final myId = ref.read(currentUserProvider)?.id;
    socket.joinPost(postId);

    final subs = <StreamSubscription<Object?>>[
      socket.commentCreated.listen((e) {
        if (e.postId != postId || e.actorId == myId) return; // own comments are added by add()
        _prepend(e.comment);
      }),
      socket.commentDeleted.listen((e) {
        if (e.postId != postId) return;
        final list = state.value;
        if (list == null) return;
        state = AsyncData([for (final c in list) if (c.id != e.commentId) c]);
      }),
      // Anything missed while offline: reload quietly, keeping the list visible.
      socket.reconnections.listen((_) => unawaited(_reload())),
    ];
    ref.onDispose(() {
      for (final s in subs) {
        unawaited(s.cancel());
      }
      socket.leavePost(postId);
    });
    return ref.watch(feedRepositoryProvider).getComments(postId);
  }

  void _prepend(PostComment comment) {
    final list = state.value;
    if (list == null || !ref.mounted || list.any((c) => c.id == comment.id)) return;
    state = AsyncData([comment, ...list]);
  }

  Future<void> _reload() async {
    final next = await AsyncValue.guard(() => ref.read(feedRepositoryProvider).getComments(postId));
    if (ref.mounted && next.hasValue) state = next;
  }

  /// Posts [text] and shows it at the top. Returns false when there was
  /// nothing to send. Throws `ApiException`.
  Future<bool> add(String text) async {
    final content = text.trim();
    if (content.isEmpty || content.length > maxLength) return false;

    final comment = await ref.read(feedRepositoryProvider).addComment(postId, content);
    if (ref.mounted) _prepend(comment);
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
