import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../domain/entities/post.dart';
import '../controllers/feed_controller.dart';
import 'comments_panel.dart';
import 'post_media.dart';

/// One post in the community stream.
class PostCard extends ConsumerStatefulWidget {
  const PostCard({super.key, required this.post});

  final Post post;

  /// Longer posts are collapsed behind "Show more" (web uses 220 chars).
  static const collapseAfter = 220;

  static Color? typeColor(PostType type) => switch (type) {
        PostType.help => const Color(0xFFCA8A04),
        PostType.emergency => const Color(0xFFDC2626),
        PostType.enquiry => const Color(0xFF7C3AED),
        PostType.general => null,
      };

  @override
  ConsumerState<PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<PostCard> {
  bool _expanded = false;
  bool _showComments = false;

  Future<void> _run(Future<void> Function(FeedController c) action) async {
    try {
      await action(ref.read(feedControllerProvider.notifier));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final typeColor = PostCard.typeColor(post.type);
    final long = post.content.length > PostCard.collapseAfter;
    final text = long && !_expanded
        ? '${post.content.substring(0, PostCard.collapseAfter).trimRight()}…'
        : post.content;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppAvatar(name: post.author.name, imagePath: post.author.avatar),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            post.author.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (post.author.isTrusted) ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.verified, size: 16, color: AppColors.primaryDarker),
                        ],
                      ],
                    ),
                    Text(
                      [
                        'in ${post.communityName}',
                        if (post.createdAt != null) timeAgo(post.createdAt!),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (typeColor != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: typeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    post.type.label,
                    style: TextStyle(color: typeColor, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          if (post.content.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(text, style: theme.textTheme.bodyMedium?.copyWith(height: 1.45)),
            if (long)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    foregroundColor: AppTheme.linkColor(context),
                  ),
                  onPressed: () => setState(() => _expanded = !_expanded),
                  child: Text(_expanded ? 'Show less' : 'Show more'),
                ),
              ),
          ],
          if (post.images.isNotEmpty || post.video != null) ...[
            const SizedBox(height: 10),
            PostMedia(images: post.images, video: post.video),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              _ActionButton(
                icon: post.isLiked ? Icons.favorite : Icons.favorite_border,
                color: post.isLiked ? AppColors.error : null,
                label: '${post.likeCount}',
                tooltip: post.isLiked ? 'Unlike' : 'Like',
                onPressed: () => _run((c) => c.toggleLike(post.id)),
              ),
              _ActionButton(
                icon: _showComments ? Icons.chat_bubble : Icons.chat_bubble_outline,
                label: '${post.commentCount}',
                tooltip: 'Comments',
                onPressed: () => setState(() => _showComments = !_showComments),
              ),
              const Spacer(),
              IconButton(
                tooltip: post.isSaved ? 'Remove from saved' : 'Save post',
                onPressed: () => _run((c) => c.toggleSave(post.id)),
                icon: Icon(
                  post.isSaved ? Icons.bookmark : Icons.bookmark_border,
                  color: post.isSaved ? AppColors.primaryDarker : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (_showComments) CommentsPanel(postId: post.id),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Tooltip(
      message: tooltip,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: fg,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: 20, color: fg),
        label: Text(label),
      ),
    );
  }
}
