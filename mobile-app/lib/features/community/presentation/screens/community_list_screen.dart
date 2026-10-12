import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/widgets/dashboard_list_view.dart';
import '../../../../core/widgets/grid_card.dart';
import '../../../../core/widgets/network_image_box.dart';
import '../../../../core/widgets/paged_list.dart';
import '../../../../core/widgets/reason_dialog.dart';
import '../../../../core/widgets/view_mode.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../home/domain/entities/home_entities.dart';
import '../../../home/presentation/controllers/home_providers.dart';
import '../../../listings/presentation/widgets/listing_cards.dart';
import '../../domain/entities/community.dart';
import '../controllers/community_controllers.dart';
import '../widgets/community_card.dart';
import '../widgets/community_filter_sheet.dart';
import '../widgets/community_grid_tile.dart';

/// Community tab: All / Joined / Trending / Mine, search + filters, a
/// "Suggested for you" rail, the paged card grid (or compact list), and
/// "New community".
class CommunityListScreen extends ConsumerStatefulWidget {
  const CommunityListScreen({super.key});

  @override
  ConsumerState<CommunityListScreen> createState() => _CommunityListScreenState();
}

class _CommunityListScreenState extends ConsumerState<CommunityListScreen> {
  late final _search = TextEditingController(text: ref.read(communityQueryProvider).search);
  Timer? _debounce;
  final _joining = <String>{};

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      ref.read(communityQueryProvider.notifier).setSearch(value);
    });
  }

  Future<void> _toggleJoin(Community c) async {
    setState(() => _joining.add(c.id));
    try {
      await ref.read(communityListProvider.notifier).setJoined(c, !c.isJoined);
      if (mounted) context.showSnack(c.isJoined ? 'Left ${c.name}' : 'Joined ${c.name}');
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _joining.remove(c.id));
    }
  }

  Future<void> _create() async {
    final saved = await context.push<bool>(AppRoutes.newCommunity);
    if (saved == true && mounted) {
      context.showSnack(tr('Community submitted — an admin will review it.'));
      ref.read(communityQueryProvider.notifier).setScope(CommunityScope.mine);
      ref.invalidate(communityListProvider);
    }
  }

  Future<void> _edit(Community c) async {
    final saved = await context.push<bool>(AppRoutes.editCommunity(c.id), extra: c);
    if (saved == true && mounted) {
      context.showSnack(tr('Community updated'));
      ref.invalidate(communityListProvider);
    }
  }

  Future<void> _delete(Community c) async {
    final ok = await confirmAction(
      context,
      title: tr('Delete ${c.name}?'),
      message: tr('All its posts and memberships are removed. This cannot be undone.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(communityListProvider.notifier).delete(c.id);
      if (mounted) context.showSnack(tr('Community deleted'));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(communityQueryProvider);
    final userId = ref.watch(currentUserProvider.select((u) => u?.id));
    final mine = query.scope == CommunityScope.mine;
    final grid = ref.watch(gridViewProvider('community'));

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-community',
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: Text(tr('New community')),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final side = ((constraints.maxWidth - DashboardListView.maxWidth) / 2).clamp(16.0, double.infinity);
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(side, 12, side, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!mine) ...[
                      Row(children: [
                        Expanded(
                          child: TextField(
                            controller: _search,
                            onChanged: _onSearchChanged,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: tr('Search communities'),
                              prefixIcon: const Icon(Icons.search),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Badge(
                          isLabelVisible: query.filters.isNotEmpty,
                          label: Text('${query.filters.length}'),
                          child: IconButton.outlined(
                            tooltip: tr('Filters'),
                            icon: const Icon(Icons.tune),
                            onPressed: () => showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              showDragHandle: true,
                              builder: (_) => const CommunityFilterSheet(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const ViewModeToggle(page: 'community'),
                      ]),
                      const SizedBox(height: 10),
                    ],
                    SegmentedButton<CommunityScope>(
                      showSelectedIcon: false,
                      segments: [
                        for (final s in CommunityScope.values) ButtonSegment(value: s, label: Text(tr(s.label))),
                      ],
                      selected: {query.scope},
                      onSelectionChanged: (s) => ref.read(communityQueryProvider.notifier).setScope(s.first),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PagedListView<Community>(
                  provider: communityListProvider,
                  padding: EdgeInsets.fromLTRB(side, 12, side, 96),
                  header: _ListHeader(query: query),
                  gridColumns: grid ? gridColumnsFor : null,
                  emptyIcon: Icons.groups_outlined,
                  emptyMessage: switch (query.scope) {
                    CommunityScope.joined => "You haven't joined any communities yet.",
                    CommunityScope.mine => "You haven't created a community yet. Tap “New community”.",
                    CommunityScope.trending => 'No communities to show yet.',
                    CommunityScope.all => query.search.isEmpty
                        ? 'No communities to show yet.'
                        : 'No communities match "${query.search}".',
                  },
                  itemBuilder: (context, c) {
                    void open() => context.push(AppRoutes.communityDetail(c.id));
                    if (mine) {
                      final onOpen = c.status == 'APPROVED' ? open : null;
                      final onEdit = c.status == 'REJECTED' ? null : () => _edit(c);
                      return grid
                          ? CommunityGridTile(
                              key: ValueKey(c.id),
                              community: c,
                              onTap: onOpen ?? onEdit ?? () {},
                              footer: _OwnerActions(community: c, onEdit: onEdit, onDelete: () => _delete(c)),
                            )
                          : _MineCard(
                              key: ValueKey(c.id),
                              community: c,
                              onOpen: onOpen,
                              onEdit: onEdit,
                              onDelete: () => _delete(c),
                            );
                    }
                    final onToggleJoin = c.isOwnedBy(userId) ? null : () => _toggleJoin(c);
                    return grid
                        ? CommunityGridTile(
                            key: ValueKey(c.id),
                            community: c,
                            busy: _joining.contains(c.id),
                            onTap: open,
                            onToggleJoin: onToggleJoin,
                          )
                        : CommunityCard(
                            key: ValueKey(c.id),
                            community: c,
                            busy: _joining.contains(c.id),
                            onTap: open,
                            onToggleJoin: onToggleJoin,
                          );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A community the user created: status, admin note, edit / delete.
class _MineCard extends StatelessWidget {
  const _MineCard({super.key, required this.community, this.onOpen, this.onEdit, required this.onDelete});

  final Community community;
  final VoidCallback? onOpen, onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CommunityCard(community: community, onTap: onOpen ?? onEdit ?? () {}),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 0, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: StatusChip(status: community.status, reason: community.rejectionReason)),
              if (onEdit != null)
                TextButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 18), label: Text(tr('Edit'))),
              TextButton.icon(
                onPressed: onDelete,
                style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(tr('Delete')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}


/// Status (+ admin note) and Edit / Delete under a grid card the user created.
class _OwnerActions extends StatelessWidget {
  const _OwnerActions({required this.community, this.onEdit, required this.onDelete});

  final Community community;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final compact = TextButton.styleFrom(minimumSize: const Size(44, 44), padding: const EdgeInsets.symmetric(horizontal: 10));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      StatusChip(status: community.status, reason: community.rejectionReason),
      const SizedBox(height: 4),
      Wrap(spacing: 8, children: [
        if (onEdit != null) TextButton(style: compact, onPressed: onEdit, child: Text(tr('Edit'))),
        TextButton(
          style: compact.copyWith(foregroundColor: WidgetStatePropertyAll(Theme.of(context).colorScheme.error)),
          onPressed: onDelete,
          child: Text(tr('Delete')),
        ),
      ]),
    ]);
  }
}

/// Above the cards: the "Suggested for you" rail (All tab, nothing searched
/// or filtered — like the web) and a title with the result count.
class _ListHeader extends ConsumerWidget {
  const _ListHeader({required this.query});

  final CommunityQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final total = ref.watch(communityListProvider.select((v) => v.value?.total ?? v.value?.items.length));
    final browsing = query.scope == CommunityScope.all && query.search.isEmpty && query.filters.isEmpty;
    final (icon, title) = switch (query.scope) {
      CommunityScope.all => (Icons.explore_outlined, 'All communities'),
      CommunityScope.joined => (Icons.how_to_reg_outlined, 'Joined communities'),
      CommunityScope.trending => (Icons.local_fire_department_outlined, 'Trending now'),
      CommunityScope.mine => (Icons.person_outline, 'My communities'),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (browsing) const _SuggestedRail(),
      Row(children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(tr(title), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        if (total != null && total > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$total',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ]),
    ]);
  }
}

/// Horizontal "Suggested for you" cards (`GET /communities/suggested`),
/// shown only when there's more than one suggestion (web rule).
class _SuggestedRail extends ConsumerWidget {
  const _SuggestedRail();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(suggestedCommunitiesProvider).value ?? const <CommunitySuggestion>[];
    if (list.length < 2) return const SizedBox.shrink();
    final theme = Theme.of(context);
    // Grows with the text size so names never clip.
    final height = MediaQuery.textScalerOf(context).scale(132).clamp(132.0, 220.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.auto_awesome, size: 20, color: Color(0xFFF59E0B)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Suggested for you'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text(
                tr('Matched to your country, interests & popularity'),
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) => _SpotlightCard(key: ValueKey(list[i].id), suggestion: list[i]),
          ),
        ),
      ]),
    );
  }
}

class _SpotlightCard extends StatelessWidget {
  const _SpotlightCard({super.key, required this.suggestion});

  final CommunitySuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final s = suggestion;
    final asCommunity = Community(id: s.id, name: s.name, image: s.image);
    return SizedBox(
      width: 240,
      child: Material(
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(AppRoutes.communityDetail(s.id)),
          child: Stack(fit: StackFit.expand, children: [
            if (s.image == null)
              DecoratedBox(decoration: BoxDecoration(gradient: coverGradient(s.name)))
            else
              NetworkImageBox(path: s.image, fallbackIcon: Icons.groups_outlined),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x1A000000), Color(0xB3000000)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                CommunityAvatar(community: asCommunity, size: 40, ring: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      s.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15, height: 1.2),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [?s.categoryName, '${s.memberCount} ${s.memberCount == 1 ? 'member' : 'members'}'].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 12),
                    ),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
