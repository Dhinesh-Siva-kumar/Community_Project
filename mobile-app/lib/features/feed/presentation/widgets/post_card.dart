import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/translation/translation.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/utils/share.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/reason_dialog.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../profile/presentation/account_safety.dart';
import '../../data/repositories/feed_repository_impl.dart';
import '../../domain/entities/post.dart';
import '../controllers/post_actions.dart';
import 'comments_panel.dart';
import 'post_media.dart';

/// One post in a stream. Like / save / comment counts are applied by
/// [actions] — the list that owns the post.
class PostCard extends StatefulWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.actions,
    this.initiallyShowComments = false,
    this.footer,
  });

  final Post post;
  final PostActions actions;
  final bool initiallyShowComments;

  /// Extra content under the action bar (e.g. status for "My posts").
  final Widget? footer;

  /// Longer posts are collapsed behind "Show more" (web uses 220 chars).
  static const collapseAfter = 220;

  static Color? typeColor(PostType type) => switch (type) {
        PostType.help => const Color(0xFFCA8A04),
        PostType.emergency => const Color(0xFFDC2626),
        PostType.enquiry => const Color(0xFF7C3AED),
        PostType.general => null,
      };

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _expanded = false;
  late bool _showComments = widget.initiallyShowComments;

  bool get _isMine =>
      ProviderScope.containerOf(context, listen: false).read(currentUserProvider)?.id == widget.post.author.id;

  Future<void> _report() async {
    final reason = await showReasonDialog(
      context,
      title: tr('Report post'),
      message: tr('Tell the admins what is wrong with this post.'),
      confirmLabel: tr('Report'),
      destructive: true,
      mustProvide: true,
    );
    if (reason == null || !mounted) return;
    try {
      await ProviderScope.containerOf(context, listen: false).read(feedRepositoryProvider).reportPost(widget.post.id, reason);
      if (mounted) context.showSnack(tr('Thanks — the admins will review this post.'));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  void _openAuthor() {
    final me = ProviderScope.containerOf(context, listen: false).read(currentUserProvider);
    final id = widget.post.author.id;
    if (me?.id == id) {
      context.push(me!.isAdmin ? AppRoutes.adminProfile : AppRoutes.profile);
    } else {
      context.push(me != null && me.isAdmin ? AppRoutes.adminUserDetail(id) : AppRoutes.memberProfile(id));
    }
  }

  void _openCommunity() {
    final me = ProviderScope.containerOf(context, listen: false).read(currentUserProvider);
    final id = widget.post.communityId;
    context.push(me != null && me.isAdmin ? AppRoutes.adminCommunityDetail(id) : AppRoutes.communityDetail(id));
  }

  Future<void> _block() => blockMember(context, userId: widget.post.author.id, name: widget.post.author.name);

  Future<void> _run(Future<void> Function(PostActions a) action) async {
    try {
      await action(widget.actions);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Content from members blocked this session disappears immediately.
    return Consumer(
      builder: (context, ref, _) => ref.watch(hiddenAuthorsProvider).contains(widget.post.author.id)
          ? const SizedBox.shrink()
          : _buildCard(context),
    );
  }

  Widget _buildCard(BuildContext context) {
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
              InkWell(
                customBorder: const CircleBorder(),
                onTap: _openAuthor,
                child: AppAvatar(name: post.author.name, imagePath: post.author.avatar),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: InkWell(
                            onTap: _openAuthor,
                            child: Text(
                              post.author.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        if (post.author.isTrusted) ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.verified, size: 16, color: AppColors.primaryDarker),
                        ],
                      ],
                    ),
                    Text.rich(
                      TextSpan(
                        style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        children: [
                          const TextSpan(text: 'in '),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.baseline,
                            baseline: TextBaseline.alphabetic,
                            child: InkWell(
                              onTap: _openCommunity,
                              child: Text(
                                post.communityName,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppTheme.linkColor(context),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          if (post.createdAt != null) TextSpan(text: ' · ${timeAgo(post.createdAt!)}'),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                  child: Text(tr(_expanded ? 'Show less' : 'Show more')),
                ),
              ),
            TranslateButton(text: post.content),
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
                label: tr('${post.likeCount}'),
                tooltip: post.isLiked ? 'Unlike' : 'Like',
                onPressed: () => _run((c) => c.toggleLike(post.id)),
              ),
              _ActionButton(
                icon: _showComments ? Icons.chat_bubble : Icons.chat_bubble_outline,
                label: tr('${post.commentCount}'),
                tooltip: tr('Comments'),
                onPressed: () => setState(() => _showComments = !_showComments),
              ),
              const Spacer(),
              IconButton(
                tooltip: tr(post.isSaved ? 'Remove from saved' : 'Save post'),
                onPressed: () => _run((c) => c.toggleSave(post.id)),
                icon: Icon(
                  post.isSaved ? Icons.bookmark : Icons.bookmark_border,
                  color: post.isSaved ? AppColors.primaryDarker : scheme.onSurfaceVariant,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: tr('More options'),
                icon: Icon(Icons.more_vert, color: scheme.onSurfaceVariant),
                onSelected: (a) => switch (a) {
                  'share' => shareItem(context, ShareType.post, post.id, title: post.communityName),
                  'block' => _block(),
                  _ => _report(),
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'share', child: ListTile(leading: const Icon(Icons.share_outlined), title: Text(tr('Share')))),
                  if (!_isMine) ...[
                    PopupMenuItem(value: 'report', child: ListTile(leading: const Icon(Icons.flag_outlined), title: Text(tr('Report post')))),
                    PopupMenuItem(value: 'block', child: ListTile(leading: const Icon(Icons.block), title: Text(tr('Block user')))),
                  ],
                ],
              ),
            ],
          ),
          ?widget.footer,
          if (_showComments)
            CommentsPanel(
              postId: post.id,
              onCommentAdded: () => widget.actions.incrementCommentCount(post.id),
            ),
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
