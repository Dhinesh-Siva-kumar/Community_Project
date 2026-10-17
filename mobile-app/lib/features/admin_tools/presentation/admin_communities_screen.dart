import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/dashboard_list_view.dart';
import '../../../core/widgets/grid_card.dart';
import '../../../core/widgets/network_image_box.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../../core/widgets/view_mode.dart';
import '../../community/data/repositories/community_repository_impl.dart';
import '../../community/domain/entities/community.dart';
import '../../community/presentation/widgets/community_grid_tile.dart';
import '../../listings/domain/listing.dart';
import '../../listings/presentation/widgets/listing_cards.dart';
import 'admin_tools_controllers.dart';

/// Admin ▸ Community: stat cards, status / visibility / type filters, sort,
/// full community cards (status, counts, badges), open / edit / delete, and
/// "New community" — the web admin Community page.
class AdminCommunitiesScreen extends ConsumerStatefulWidget {
  const AdminCommunitiesScreen({super.key});

  @override
  ConsumerState<AdminCommunitiesScreen> createState() => _AdminCommunitiesScreenState();
}

class _AdminCommunitiesScreenState extends ConsumerState<AdminCommunitiesScreen> {
  late final _search = TextEditingController(text: ref.read(adminCommunityQueryProvider).search);
  Timer? _debounce;

  AdminCommunityQueryController get _q => ref.read(adminCommunityQueryProvider.notifier);

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _refreshAll() {
    ref
      ..invalidate(adminCommunitiesProvider)
      ..invalidate(communityStatsProvider);
  }

  Future<void> _create() async {
    final saved = await context.push<bool>(AppRoutes.adminNewCommunity);
    if (saved == true && mounted) {
      context.showSnack(tr('Community created'));
      _refreshAll();
    }
  }

  Future<void> _edit(Community c) async {
    final saved = await context.push<bool>(AppRoutes.adminEditCommunity(c.id), extra: c);
    if (saved == true && mounted) {
      context.showSnack(tr('Community updated'));
      _refreshAll();
    }
  }

  Future<void> _delete(Community c) async {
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
      if (mounted) context.showSnack(tr('Community deleted'));
      _refreshAll();
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _filters() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const _FilterSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = ref.watch(adminCommunityQueryProvider);
    final stats = ref.watch(communityStatsProvider).value;
    final extraFilters = (q.visibility != null ? 1 : 0) + (q.hubOnly ? 1 : 0) + (q.defaultOnly ? 1 : 0);

    Widget stat(String label, int? n, VoidCallback onTap, bool selected) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: FilterChip(
            label: Text('${tr(label)}${n == null ? '' : ' $n'}'),
            selected: selected,
            onSelected: (_) => onTap(),
          ),
        );

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'admin-new-community',
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: Text(tr('New community')),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final side = ((constraints.maxWidth - DashboardListView.maxWidth) / 2).clamp(16.0, double.infinity);
          return PagedListView<Community>(
            provider: adminCommunitiesProvider,
            padding: EdgeInsets.fromLTRB(side, 12, side, 96),
            emptyIcon: Icons.groups_outlined,
            emptyMessage: tr('No communities match.'),
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    stat('All', stats?.total, _q.reset, q.status == null && extraFilters == 0),
                    stat('Global', stats?.global, () => _q.update((x) => x.copyWith(visibility: 'global')), q.visibility == 'global'),
                    stat('Private', stats?.private, () => _q.update((x) => x.copyWith(visibility: 'private')), q.visibility == 'private'),
                    stat('Default', stats?.isDefault, () => _q.update((x) => x.copyWith(defaultOnly: !x.defaultOnly)), q.defaultOnly),
                    stat('Pending', stats?.pending, () => _q.update((x) => x.copyWith(status: 'PENDING')), q.status == 'PENDING'),
                  ]),
                ),
                if (stats != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${NumberFormat.decimalPattern().format(stats.totalMembers)} ${tr('members in total')}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      onChanged: (v) {
                        _debounce?.cancel();
                        _debounce = Timer(const Duration(milliseconds: 350), () => _q.update((x) => x.copyWith(search: v)));
                      },
                      decoration: InputDecoration(hintText: tr('Search communities'), prefixIcon: const Icon(Icons.search), isDense: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Badge(
                    isLabelVisible: extraFilters > 0,
                    label: Text('$extraFilters'),
                    child: IconButton.outlined(tooltip: tr('Filters'), onPressed: _filters, icon: const Icon(Icons.tune)),
                  ),
                  const SizedBox(width: 8),
                  const ViewModeToggle(page: 'admin-communities'),
                ]),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final (v, l) in const [
                      (null, 'All'),
                      ('active', 'Active'),
                      ('inactive', 'Inactive'),
                      ('PENDING', 'Pending approval'),
                      ('NEEDS_INFO', 'Needs more info'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(tr(l)),
                          selected: q.status == v,
                          onSelected: (_) => _q.update((x) => x.copyWith(status: v)),
                        ),
                      ),
                  ]),
                ),
              ],
            ),
            gridColumns: ref.watch(gridViewProvider('admin-communities')) ? gridColumnsFor : null,
            itemBuilder: (context, c) => ref.watch(gridViewProvider('admin-communities'))
                ? CommunityGridTile(
                    key: ValueKey(c.id),
                    community: c,
                    onTap: () => context.push(AppRoutes.adminCommunityDetail(c.id)),
                    footer: _AdminGridFooter(
                      community: c,
                      onOpen: () => context.push(AppRoutes.adminCommunityDetail(c.id)),
                      onEdit: () => _edit(c),
                      onDelete: () => _delete(c),
                    ),
                  )
                : AdminCommunityCard(
                    key: ValueKey(c.id),
                    community: c,
                    onOpen: () => context.push(AppRoutes.adminCommunityDetail(c.id)),
                    onEdit: () => _edit(c),
                    onDelete: () => _delete(c),
                  ),
          );
        },
      ),
    );
  }
}

/// Visibility / type / default filters and sort (bottom sheet).
class _FilterSheet extends ConsumerWidget {
  const _FilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(adminCommunityQueryProvider);
    final n = ref.read(adminCommunityQueryProvider.notifier);
    Widget section(String title, List<Widget> chips) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(title), style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: chips),
          ]),
        );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          section('Visibility', [
            for (final (v, l) in const [(null, 'Any'), ('global', 'Global'), ('private', 'Private')])
              ChoiceChip(label: Text(tr(l)), selected: q.visibility == v, onSelected: (_) => n.update((x) => x.copyWith(visibility: v))),
          ]),
          section('Type', [
            FilterChip(label: Text(tr('Hub only')), selected: q.hubOnly, onSelected: (v) => n.update((x) => x.copyWith(hubOnly: v))),
            FilterChip(label: Text(tr('Default only')), selected: q.defaultOnly, onSelected: (v) => n.update((x) => x.copyWith(defaultOnly: v))),
          ]),
          section('Sort by', [
            for (final (v, l) in const [('joined', 'Newest'), ('name', 'Name'), ('members', 'Members'), ('posts', 'Posts')])
              ChoiceChip(label: Text(tr(l)), selected: q.sortBy == v, onSelected: (_) => n.update((x) => x.copyWith(sortBy: v))),
          ]),
          OutlinedButton(onPressed: () => n.reset(), child: Text(tr('Clear filters'))),
        ]),
      ),
    );
  }
}

/// A community as the admin sees it: status, counts, badges and actions.
class AdminCommunityCard extends StatelessWidget {
  const AdminCommunityCard({
    super.key,
    required this.community,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final Community community;
  final VoidCallback onOpen, onEdit, onDelete;

  @override
  Widget build(BuildContext context) {
    final c = community;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final status = c.adminStatus;
    final statusColor = switch (status) {
      'ACTIVE' => AppColors.success,
      'INACTIVE' => theme.colorScheme.onSurfaceVariant,
      _ => StatusChip.colorOf(status),
    };
    final statusText = switch (status) {
      'ACTIVE' => tr('Active'),
      'INACTIVE' => tr('Inactive'),
      _ => statusLabel(status),
    };

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NetworkImageBox(
                path: c.image,
                width: 56,
                height: 56,
                borderRadius: BorderRadius.circular(12),
                fallbackIcon: Icons.groups_outlined,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                  Text(
                    statusText,
                    style: TextStyle(color: statusColor, fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                  if (c.description.isNotEmpty)
                    Text(c.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted),
                ]),
              ),
              PopupMenuButton<String>(
                tooltip: tr('Actions'),
                onSelected: (a) => switch (a) {
                  'open' => onOpen(),
                  'edit' => onEdit(),
                  _ => onDelete(),
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'open', child: Text(tr('View'))),
                  PopupMenuItem(value: 'edit', child: Text(tr('Edit'))),
                  PopupMenuItem(value: 'delete', child: Text(tr('Delete'))),
                ],
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              SmallBadge('${c.memberCount} ${tr('members')}'),
              SmallBadge('${c.postCount} ${tr('posts')}'),
              if (c.isHub) SmallBadge(tr('Hub')),
              SmallBadge(tr(c.visibilityLabel)),
              if (c.isDefault) SmallBadge(tr('Default')),
              for (final m in c.modes) SmallBadge(tr(_modeLabel(m))),
              if (c.categoryName != null) SmallBadge(c.categoryName!),
              // The official worldwide hub has no country — omit the badge rather than show "Not specified".
              if (c.country != null) SmallBadge(c.country!),
              if (c.createdAt != null) SmallBadge(DateFormat('d MMM y').format(c.createdAt!)),
            ]),
            if (c.needsInfo && c.rejectionReason != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('${tr('Admin note')}: ${c.rejectionReason}', style: TextStyle(color: statusColor, fontSize: 12)),
              ),
          ]),
        ),
      ),
    );
  }

  static String _modeLabel(String m) => switch (m) {
        'HELP' => 'Help',
        'EMERGENCY' => 'Emergency',
        _ => 'Enquiry',
      };
}

/// Admin status (Active / Inactive / approval state) and the actions menu
/// under a community grid card.
class _AdminGridFooter extends StatelessWidget {
  const _AdminGridFooter({required this.community, required this.onOpen, required this.onEdit, required this.onDelete});

  final Community community;
  final VoidCallback onOpen, onEdit, onDelete;

  @override
  Widget build(BuildContext context) {
    final status = community.adminStatus;
    final color = switch (status) {
      'ACTIVE' => AppColors.success,
      'INACTIVE' => Theme.of(context).colorScheme.onSurfaceVariant,
      _ => StatusChip.colorOf(status),
    };
    final text = switch (status) {
      'ACTIVE' => tr('Active'),
      'INACTIVE' => tr('Inactive'),
      _ => statusLabel(status),
    };
    return Row(children: [
      Expanded(child: Align(alignment: Alignment.centerLeft, child: InfoPill(icon: Icons.circle, label: text, color: color))),
      PopupMenuButton<String>(
        tooltip: tr('Actions'),
        onSelected: (a) => switch (a) {
          'open' => onOpen(),
          'edit' => onEdit(),
          _ => onDelete(),
        },
        itemBuilder: (_) => [
          PopupMenuItem(value: 'open', child: Text(tr('View'))),
          PopupMenuItem(value: 'edit', child: Text(tr('Edit'))),
          PopupMenuItem(value: 'delete', child: Text(tr('Delete'))),
        ],
      ),
    ]);
  }
}
