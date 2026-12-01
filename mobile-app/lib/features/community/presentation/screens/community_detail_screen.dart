import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/utils/share.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/async_section.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../../../core/widgets/network_image_box.dart';
import '../../../../core/widgets/paged_list.dart';
import '../../../../core/widgets/reason_dialog.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../chat/data/chat_repository.dart' show chatEnabledProvider;
import '../../../community_chat/data/community_chat_socket.dart';
import '../../../feed/data/repositories/feed_repository_impl.dart';
import '../../../feed/domain/entities/post.dart';
import '../../../feed/presentation/widgets/post_card.dart';
import '../../../listings/domain/listing.dart';
import '../../data/repositories/community_repository_impl.dart';
import '../../domain/entities/community.dart';
import '../controllers/community_controllers.dart';
import '../widgets/community_card.dart';

/// One community: header with Join/Leave, then Posts / My posts / Members /
/// About tabs. Members get a "New post" button.
class CommunityDetailScreen extends ConsumerWidget {
  const CommunityDetailScreen({super.key, required this.communityId, this.admin = false});

  final String communityId;

  /// Admin console view: every post status, moderation, edit / delete.
  final bool admin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final community = ref.watch(communityDetailProvider(communityId));
    final title = community.value?.name ?? 'Community';

    if (!community.hasValue) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: community.hasError
            ? ErrorView(
                message: AsyncSection.errorMessage(community.error),
                onRetry: () => ref.invalidate(communityDetailProvider(communityId)),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    }
    return _Loaded(community: community.requireValue, admin: admin);
  }
}

class _Loaded extends ConsumerStatefulWidget {
  const _Loaded({required this.community, required this.admin});

  final Community community;
  final bool admin;

  @override
  ConsumerState<_Loaded> createState() => _LoadedState();
}

class _LoadedState extends ConsumerState<_Loaded> {
  bool _busy = false;

  Future<void> _toggleJoin() async {
    final c = widget.community;
    if (c.isJoined) {
      final ok = await confirmAction(
        context,
        title: tr('Leave ${c.name}?'),
        message: tr("You'll stop seeing its posts in your stream and can't post here."),
        confirmLabel: tr('Leave'),
        destructive: true,
      );
      if (!ok) return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(communityDetailProvider(c.id).notifier).setJoined(!c.isJoined);
      if (mounted) context.showSnack(tr(c.isJoined ? 'You left {name}' : 'Welcome to {name}!').replaceAll('{name}', c.name));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _newPost() async {
    // A leftover "Welcome to…" snack would cover the Post button.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final created = await context.push<bool>(AppRoutes.newPost(widget.community.id));
    if (created == true && mounted) {
      context.showSnack(tr('Post submitted — it will appear after approval.'));
      ref.invalidate(myPostsProvider(widget.community.id));
    }
  }

  Future<void> _adminEdit() async {
    final saved = await context.push<bool>(AppRoutes.adminEditCommunity(widget.community.id), extra: widget.community);
    if (saved == true && mounted) {
      context.showSnack(tr('Community updated'));
      ref.invalidate(communityDetailProvider(widget.community.id));
    }
  }

  Future<void> _adminDelete() async {
    final c = widget.community;
    final ok = await confirmAction(
      context,
      title: '${tr('Delete')} ${c.name}?',
      message: tr('All its posts and memberships are removed. This cannot be undone.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(communityRepositoryProvider).deleteCommunity(c.id);
      if (mounted) {
        context.showSnack(tr('Community deleted'));
        context.pop(true);
      }
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.community;
    final admin = widget.admin;
    final userId = ref.watch(currentUserProvider.select((u) => u?.id));
    final owner = c.isOwnedBy(userId);
    final canPost = !admin && (c.isJoined || owner);
    // Group chat shows only while chat is switched on server-side (CHAT_ENABLED); no request is made otherwise.
    final chatOn = ref.watch(chatEnabledProvider).value ?? false;
    final chat = chatOn ? ref.watch(communityChatStateProvider(c.id)).value : null;
    final tabs = admin ? const ['Posts', 'Members', 'About'] : const ['Posts', 'My posts', 'Members', 'About'];

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: tr('Share'),
              icon: const Icon(Icons.share_outlined),
              onPressed: () => shareItem(context, ShareType.community, c.id, title: c.name),
            ),
            if (chat != null && chat.visible)
              IconButton(
                tooltip: tr('Community chat'),
                icon: Badge(
                  isLabelVisible: chat.available && !chat.muted && chat.unread > 0,
                  label: Text(chat.unread > 99 ? '99+' : '${chat.unread}'),
                  child: const Icon(Icons.forum_outlined),
                ),
                onPressed: () async {
                  await context.push(admin ? AppRoutes.adminCommunityChat(c.id) : AppRoutes.communityChat(c.id), extra: c.name);
                  if (context.mounted) ref.invalidate(communityChatStateProvider(c.id));
                },
              ),
            if (admin) ...[
              IconButton(tooltip: tr('Edit'), onPressed: _adminEdit, icon: const Icon(Icons.edit_outlined)),
              IconButton(tooltip: tr('Delete'), onPressed: _adminDelete, icon: const Icon(Icons.delete_outline)),
            ],
          ],
        ),
        floatingActionButton: canPost
            ? FloatingActionButton.extended(
                onPressed: _newPost,
                icon: const Icon(Icons.edit_outlined),
                label: Text(tr('New post')),
              )
            : null,
        body: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverToBoxAdapter(
              child: _Header(
                community: c,
                owner: owner && !admin,
                busy: _busy,
                onToggleJoin: owner || admin || (c.isReadonly && c.isJoined) ? null : _toggleJoin,
              ),
            ),
            SliverPersistentHeader(pinned: true, delegate: _TabBarHeader(context, tabs)),
          ],
          body: TabBarView(
            children: [
              _PostsTab(community: c, admin: admin),
              if (!admin) _MyPostsTab(community: c),
              _MembersTab(communityId: c.id),
              _AboutTab(community: c, admin: admin),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.community,
    required this.owner,
    required this.busy,
    required this.onToggleJoin,
  });

  final Community community;
  final bool owner;
  final bool busy;
  final VoidCallback? onToggleJoin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = community;
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          NetworkImageBox(
            path: c.image,
            width: 64,
            height: 64,
            borderRadius: BorderRadius.circular(14),
            fallbackIcon: Icons.groups_outlined,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _Chip(c.visibilityLabel),
                    if (c.isHub) const _Chip('Hub'),
                    if (c.categoryName != null) _Chip(c.categoryName!),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  tr('${c.memberCount} ${c.memberCount == 1 ? 'member' : 'members'} · ${c.postCount} posts'),
                  style: muted,
                ),
                if (owner) Text(tr('You created this community'), style: muted),
              ],
            ),
          ),
          if (onToggleJoin != null) ...[
            const SizedBox(width: 8),
            JoinButton(joined: c.isJoined, busy: busy, onPressed: onToggleJoin!),
          ],
        ],
      ),
    );
  }
}

class _TabBarHeader extends SliverPersistentHeaderDelegate {
  _TabBarHeader(BuildContext context, this.labels) : _background = Theme.of(context).scaffoldBackgroundColor;

  final Color _background;
  final List<String> labels;

  TabBar get _tabBar => TabBar(
    isScrollable: true,
    tabAlignment: TabAlignment.start,
    tabs: [for (final l in labels) Tab(text: tr(l))],
  );

  @override
  double get minExtent => _tabBar.preferredSize.height;

  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      ColoredBox(color: _background, child: _tabBar);

  @override
  bool shouldRebuild(_TabBarHeader oldDelegate) =>
      oldDelegate._background != _background || oldDelegate.labels.length != labels.length;
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: TextStyle(fontSize: 12, color: scheme.onPrimaryContainer)),
    );
  }
}

// ── Tabs ────────────────────────────────────────────────────────────────────

class _PostsTab extends ConsumerStatefulWidget {
  const _PostsTab({required this.community, this.admin = false});

  final Community community;
  final bool admin;

  @override
  ConsumerState<_PostsTab> createState() => _PostsTabState();
}

class _PostsTabState extends ConsumerState<_PostsTab> {
  PostType? _type;

  @override
  Widget build(BuildContext context) {
    final c = widget.community;
    final provider = communityPostsProvider(c.id);
    final types = c.postTypes.where((t) => t != PostType.general).toList();

    return PagedListView<Post>(
      provider: provider,
      emptyIcon: Icons.forum_outlined,
      emptyMessage: _type == null
          ? 'No posts here yet.${c.isJoined ? ' Be the first to share something!' : ''}'
          : 'No ${_type!.label.toLowerCase()} posts yet.',
      // Admins get every status; like the web, rejected / needs-info posts
      // stay in Approval, pending ones show here with a chip.
      filter: (p) =>
          (_type == null || p.type == _type) &&
          (!widget.admin || p.status == PostStatus.approved || p.status == PostStatus.pending),
      header: types.isEmpty
          ? null
          : Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(tr('All')),
                  selected: _type == null,
                  onSelected: (_) => setState(() => _type = null),
                ),
                for (final t in types)
                  ChoiceChip(
                    label: Text(tr(t.label)),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
              ],
            ),
      itemBuilder: (context, post) => PostCard(
        key: ValueKey(post.id),
        post: post,
        actions: ref.read(provider.notifier),
        footer: widget.admin
            ? PostStatusFooter(
                post: post,
                showApproved: false,
                onDelete: () => _adminDeletePost(post),
              )
            : null,
      ),
    );
  }

  Future<void> _adminDeletePost(Post post) async {
    final ok = await confirmAction(
      context,
      title: tr('Delete this post?'),
      message: tr('This removes it for everyone. It cannot be undone.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(feedRepositoryProvider).deletePost(post.id);
      ref.read(communityPostsProvider(widget.community.id).notifier).updateItems(
            (items) => [for (final p in items) if (p.id != post.id) p],
          );
      if (mounted) context.showSnack(tr('Post deleted'));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }
}

class _MyPostsTab extends ConsumerWidget {
  const _MyPostsTab({required this.community});

  final Community community;

  Future<void> _delete(BuildContext context, WidgetRef ref, Post post) async {
    final ok = await confirmAction(
      context,
      title: tr('Delete this post?'),
      message: tr('This removes it for everyone. It cannot be undone.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(myPostsProvider(community.id).notifier).delete(post.id);
      ref.invalidate(communityPostsProvider(community.id));
      if (context.mounted) context.showSnack(tr('Post deleted'));
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, Post post) async {
    final saved = await context.push<bool>(AppRoutes.editPost(community.id, post.id), extra: post);
    if (saved == true && context.mounted) {
      context.showSnack(tr('Post updated'));
      ref
        ..invalidate(myPostsProvider(community.id))
        ..invalidate(communityPostsProvider(community.id));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = myPostsProvider(community.id);
    return PagedListView<Post>(
      provider: provider,
      emptyIcon: Icons.edit_note_outlined,
      emptyMessage: community.isJoined
          ? "You haven't posted here yet."
          : 'Join this community to post.',
      itemBuilder: (context, post) => PostCard(
        key: ValueKey(post.id),
        post: post,
        actions: ref.read(provider.notifier),
        footer: PostStatusFooter(
          post: post,
          onDelete: () => _delete(context, ref, post),
          onEdit: () => _edit(context, ref, post),
        ),
      ),
    );
  }
}

/// Moderation status of the user's own post, with the admin's reason.
class PostStatusFooter extends StatelessWidget {
  const PostStatusFooter({super.key, required this.post, this.onDelete, this.onEdit, this.showApproved = true});

  final Post post;
  final VoidCallback? onDelete, onEdit;

  /// False hides the chip for approved posts (admin community view).
  final bool showApproved;

  static Color colorOf(PostStatus s) => switch (s) {
        PostStatus.pending => AppColors.primaryDarker,
        PostStatus.approved => AppColors.success,
        PostStatus.needsInfo => const Color(0xFF7C3AED),
        PostStatus.rejected => AppColors.error,
      };

  @override
  Widget build(BuildContext context) {
    final color = colorOf(post.status);
    final reason = post.rejectionReason;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (showApproved || post.status != PostStatus.approved)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  post.status.label,
                  style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              const Spacer(),
              if (onEdit != null)
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(tr('Edit')),
                ),
              if (onDelete != null)
                TextButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: Text(tr('Delete')),
                  style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
          if (reason != null && reason.isNotEmpty && post.status != PostStatus.approved)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(tr('Admin note: $reason'), style: TextStyle(color: color)),
            ),
        ],
      ),
    );
  }
}

class _MembersTab extends StatelessWidget {
  const _MembersTab({required this.communityId});

  final String communityId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PagedListView<CommunityMember>(
      provider: communityMembersProvider(communityId),
      separator: 0,
      emptyIcon: Icons.people_outline,
      emptyMessage: tr('No members yet.'),
      itemBuilder: (context, m) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: AppAvatar(name: m.name, imagePath: m.avatar),
        title: Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          [
            '@${m.userName}',
            ?m.country,
            if (m.joinedAt != null) 'joined ${timeAgo(m.joinedAt!)}',
          ].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _AboutTab extends StatelessWidget {
  const _AboutTab({required this.community, this.admin = false});

  final Community community;
  final bool admin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = community;
    Widget row(IconData icon, String label, String? value) => value == null || value.isEmpty
        ? const SizedBox.shrink()
        : ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Icon(icon),
            title: Text(tr(label)),
            subtitle: Text(value),
          );
    String modeLabel(String m) => tr(switch (m) {
          'HELP' => 'Help',
          'EMERGENCY' => 'Emergency',
          _ => 'Enquiry',
        });

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      children: [
        if (c.description.isNotEmpty) Text(c.description, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 8),
        if (admin) ...[
          row(
            Icons.verified_outlined,
            'Status',
            [
              switch (c.adminStatus) {
                'ACTIVE' => tr('Active'),
                'INACTIVE' => tr('Inactive'),
                _ => statusLabel(c.status),
              },
              if (c.rejectionReason != null && c.status != 'APPROVED') c.rejectionReason!,
            ].join(' — '),
          ),
          row(Icons.hub_outlined, 'Type', c.isHub ? tr('Hub') : tr('Individual')),
          if (c.isDefault) row(Icons.star_outline, 'Default', tr('Members join automatically')),
          row(Icons.forum_outlined, 'Modes', [for (final m in c.modes) modeLabel(m)].join(', ')),
          row(Icons.people_outline, 'Members', '${c.memberCount}'),
          row(Icons.article_outlined, 'Posts', '${c.postCount}'),
        ],
        row(Icons.visibility_outlined, 'Visibility', tr(c.visibilityLabel)),
        row(Icons.category_outlined, 'Category', c.categoryName),
        row(Icons.public, 'Country', c.country),
        row(Icons.place_outlined, 'Location', c.location),
        row(
          Icons.person_outline,
          admin ? 'Owner' : 'Created by',
          [?c.createdByName, if (admin && c.createdByUserName != null) '@${c.createdByUserName}'].join(' '),
        ),
        if (c.createdAt != null) row(Icons.event_outlined, 'Created', timeAgo(c.createdAt!)),
        if (c.rules.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(tr('Community rules'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final (i, rule) in c.rules.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(tr('${i + 1}. $rule')),
            ),
        ],
      ],
    );
  }
}
