import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';
import 'package:tamilya/features/chat/presentation/emoji_panel.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/async_section.dart';
import '../../../../core/widgets/reason_dialog.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/comments_controller.dart';

/// Inline comments under a post: a compose box plus the latest comments.
class CommentsPanel extends ConsumerStatefulWidget {
  const CommentsPanel({super.key, required this.postId, this.onCommentAdded});

  final String postId;

  /// Lets the owning list bump the post's comment count.
  final VoidCallback? onCommentAdded;

  @override
  ConsumerState<CommentsPanel> createState() => _CommentsPanelState();
}

class _CommentsPanelState extends ConsumerState<CommentsPanel> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_controller.text.trim().isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final added =
          await ref.read(postCommentsProvider(widget.postId).notifier).add(_controller.text);
      _controller.clear();
      if (added) widget.onCommentAdded?.call();
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(String commentId) async {
    final ok = await confirmAction(
      context,
      title: tr('Delete comment?'),
      message: tr('This removes it for everyone. It cannot be undone.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(postCommentsProvider(widget.postId).notifier).delete(commentId);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final comments = ref.watch(postCommentsProvider(widget.postId));
    final me = ref.watch(currentUserProvider);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconButton(
              tooltip: tr('Emoji'),
              onPressed: _sending ? null : () => showEmojiSheet(context, _controller, maxLength: CommentsController.maxLength),
              icon: const Icon(Icons.emoji_emotions_outlined),
            ),
            Expanded(
              child: TextField(
                controller: _controller,
                maxLength: CommentsController.maxLength,
                minLines: 1,
                maxLines: 4,
                enabled: !_sending,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: tr('Write a comment…'),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: tr('Send comment'),
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded),
            ),
          ],
        ),
        AsyncSection(
          value: comments,
          skeletonHeight: 48,
          onRetry: () => ref.invalidate(postCommentsProvider(widget.postId)),
          data: (list) => list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    tr('No comments yet. Be the first!'),
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                )
              : Column(
                  children: [
                    for (final c in list)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppAvatar(
                              name: c.author?.name ?? '?',
                              imagePath: c.author?.avatar,
                              size: 30,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surfaceContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      [
                                        c.author?.name ?? 'Member',
                                        if (c.createdAt != null) timeAgo(c.createdAt!),
                                      ].join(' · '),
                                      style: theme.textTheme.labelMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(c.content),
                                  ],
                                ),
                              ),
                            ),
                            if (me != null && (me.isAdmin || c.author?.id == me.id))
                              IconButton(
                                tooltip: tr('Delete comment'),
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.delete_outline, size: 18),
                                onPressed: () => _delete(c.id),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
