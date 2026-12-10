import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../chat/data/chat_repository.dart';
import '../../follows/data/follow_repository.dart';
import '../data/members_repository.dart';
import 'member_tabs.dart';

/// A member's public card with a Message button that opens a direct chat.
class MemberProfileScreen extends ConsumerStatefulWidget {
  const MemberProfileScreen({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<MemberProfileScreen> createState() =>
      _MemberProfileScreenState();
}

class _MemberProfileScreenState extends ConsumerState<MemberProfileScreen> {
  bool _starting = false;
  bool _followBusy = false;

  Future<void> _follow(Member m) async {
    if (_followBusy) return;
    setState(() => _followBusy = true);
    try {
      await ref.read(followRepositoryProvider).follow(m.id);
      ref.invalidate(memberProvider(widget.userId));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  Future<void> _unfollowOrCancel(Member m) async {
    if (_followBusy) return;
    setState(() => _followBusy = true);
    try {
      await ref.read(followRepositoryProvider).unfollow(m.id);
      ref.invalidate(memberProvider(widget.userId));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  Widget _followButton(Member m) {
    if (m.followStatus == 'NONE') {
      return FilledButton.icon(
        onPressed: _followBusy ? null : () => _follow(m),
        icon: _followBusy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.person_add_alt),
        label: Text(tr(m.followsYou ? 'Follow Back' : 'Follow')),
      );
    }
    final theme = Theme.of(context);
    return PopupMenuButton<String>(
      enabled: !_followBusy,
      onSelected: (_) => _unfollowOrCancel(m),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'unfollow',
          child: Text(
            tr(m.followStatus == 'PENDING' ? 'Cancel request' : 'Unfollow'),
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outline),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_followBusy)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(
                m.followStatus == 'PENDING'
                    ? Icons.hourglass_empty
                    : Icons.check,
                size: 18,
              ),
            const SizedBox(width: 8),
            Text(tr(m.followStatus == 'PENDING' ? 'Requested' : 'Following')),
          ],
        ),
      ),
    );
  }

  Widget _statButton(
    ThemeData theme,
    int count,
    String label,
    VoidCallback onTap,
  ) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Column(
        children: [
          Text(
            '$count',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _message(Member m) async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final conv = await ref.read(chatRepositoryProvider).start(m.id);
      if (!mounted) return;
      await context.push(
        AppRoutes.messageThread(conv.id),
        extra: m.displayName,
      );
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final member = ref.watch(memberProvider(widget.userId));
    final me = ref.watch(currentUserProvider)?.id;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(tr('Member'))),
      body: SafeArea(
        child: member.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => ListView(
            padding: const EdgeInsets.all(24),
            children: [
              AsyncSection<Member>(
                value: member,
                onRetry: () => ref.invalidate(memberProvider(widget.userId)),
                data: (_) => const SizedBox.shrink(),
              ),
            ],
          ),
          data: (m) {
            final tabs = MemberTab.forViewer(isSelf: m.id == me);
            return DefaultTabController(
              key: ValueKey(tabs.length),
              length: tabs.length,
              child: NestedScrollView(
                headerSliverBuilder: (context, _) => [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                      child: Column(
                        children: [
                          Center(
                            child: AppAvatar(
                              name: m.displayName,
                              imagePath: m.avatar,
                              size: 96,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            m.displayName,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineSmall,
                          ),
                          Text(
                            '@${m.userName}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (m.occupation != null) ...[
                            const SizedBox(height: 8),
                            Text(m.occupation!),
                          ],
                          if (m.place != null && m.place!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(m.place!, style: theme.textTheme.bodySmall),
                          ],
                          if (m.joinedAt != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              tr(
                                'Joined ${DateFormat.yMMMd().format(m.joinedAt!)}',
                              ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _statButton(
                                theme,
                                m.followersCount,
                                tr('Followers'),
                                () => context.push(
                                  AppRoutes.memberFollowers(m.id),
                                ),
                              ),
                              const SizedBox(width: 24),
                              _statButton(
                                theme,
                                m.followingCount,
                                tr('Following'),
                                () => context.push(
                                  AppRoutes.memberFollowing(m.id),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          if (m.id != me)
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 10,
                              children: [
                                _followButton(m),
                                if (m.chatAllowed &&
                                    (ref.watch(chatEnabledProvider).value ??
                                        false))
                                  FilledButton.icon(
                                    onPressed: _starting
                                        ? null
                                        : () => _message(m),
                                    icon: const Icon(Icons.chat_bubble_outline),
                                    label: Text(tr('Message')),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _TabBarDelegate(
                      TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        tabs: [
                          for (final t in tabs)
                            Tab(
                              icon: Icon(t.icon, size: 20),
                              text: tr(t.label),
                            ),
                        ],
                      ),
                      theme.scaffoldBackgroundColor,
                    ),
                  ),
                ],
                body: TabBarView(
                  children: [
                    for (final t in tabs)
                      t == MemberTab.reels
                          ? MemberTabBody(tab: t, member: m)
                          : SingleChildScrollView(
                              child: MemberTabBody(tab: t, member: m),
                            ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  _TabBarDelegate(this.bar, this.background);

  final TabBar bar;
  final Color background;

  @override
  double get minExtent => bar.preferredSize.height;
  @override
  double get maxExtent => bar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => ColoredBox(color: background, child: bar);

  @override
  bool shouldRebuild(_TabBarDelegate old) =>
      old.bar != bar || old.background != background;
}
