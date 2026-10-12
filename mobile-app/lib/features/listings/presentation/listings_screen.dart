import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/dashboard_list_view.dart';
import '../../../core/widgets/grid_card.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/view_mode.dart';
import '../domain/listing.dart';
import 'listing_controllers.dart';
import 'listing_filter_sheet.dart';
import 'widgets/listing_cards.dart';

/// Jobs / Business / Events list: search, All / Saved / Mine, quick filters.
/// Used as a tab body (Jobs, Business) or inside [EventsScreen].
class ListingsScreen extends ConsumerStatefulWidget {
  const ListingsScreen({super.key, required this.kind, this.admin = false});

  final ListingKind kind;

  /// Admin console: every item with its status, no Saved/Mine, no bookmarks.
  final bool admin;

  @override
  ConsumerState<ListingsScreen> createState() => _ListingsScreenState();
}

class _ListingsScreenState extends ConsumerState<ListingsScreen> {
  late final _search = TextEditingController(text: ref.read(listingQueryProvider(widget.kind)).search);
  Timer? _debounce;

  ListingQueryController get _query => ref.read(listingQueryProvider(widget.kind).notifier);

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _query.setSearch(value));
  }

  Future<void> _toggleSave(Listing item) async {
    try {
      await ref.read(listingListProvider(widget.kind).notifier).toggleSave(item);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final query = ref.watch(listingQueryProvider(kind));
    final page = widget.admin ? 'admin-${kind.api}' : kind.api;
    final grid = ref.watch(gridViewProvider(page));

    final list = LayoutBuilder(
      builder: (context, constraints) {
        final side = ((constraints.maxWidth - DashboardListView.maxWidth) / 2).clamp(16.0, double.infinity);
        return PagedListView<Listing>(
          provider: listingListProvider(kind),
          padding: EdgeInsets.fromLTRB(side, 12, side, 96),
          gridColumns: grid ? gridColumnsFor : null,
          emptyIcon: switch (kind) {
            ListingKind.jobs => Icons.work_outline,
            ListingKind.business => Icons.storefront_outlined,
            ListingKind.events => Icons.event_outlined,
          },
          emptyMessage: switch (query.scope) {
            ListingScope.saved => 'Nothing saved yet. Tap the bookmark on any ${kind.singular} to save it.',
            ListingScope.mine => "You haven't posted any ${kind.label.toLowerCase()} yet. You can add them on the web for now.",
            ListingScope.all => query.search.isEmpty && query.filters.length <= defaultFilters(kind).length
                ? 'No ${kind.label.toLowerCase()} to show yet.'
                : 'No ${kind.label.toLowerCase()} match your search.',
          },
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: _onSearch,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: tr('Search ${kind.label.toLowerCase()}'),
                      prefixIcon: const Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Badge(
                  isLabelVisible: activeSheetFilters(kind, query.filters) > 0,
                  label: Text('${activeSheetFilters(kind, query.filters)}'),
                  child: IconButton.outlined(
                    tooltip: tr('Filters'),
                    icon: const Icon(Icons.tune),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (_) => ListingFilterSheet(kind: kind),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ViewModeToggle(page: page),
              ]),
              if (!widget.admin) ...[
              const SizedBox(height: 10),
              SegmentedButton<ListingScope>(
                showSelectedIcon: false,
                segments: [
                  for (final s in ListingScope.values) ButtonSegment(value: s, label: Text(tr(s.label))),
                ],
                selected: {query.scope},
                onSelectionChanged: (s) => _query.setScope(s.first),
              ),
              ],
              const SizedBox(height: 8),
              _Filters(kind: kind, admin: widget.admin),
            ],
          ),
          itemBuilder: (context, item) {
            final showStatus = widget.admin || query.scope == ListingScope.mine;
            void open() => context.push(AppRoutes.listingDetail(kind, item.id, admin: widget.admin));
            final onToggleSave = widget.admin ? null : () => _toggleSave(item);
            return grid
                ? ListingGridTile(
                    key: ValueKey(item.id),
                    listing: item,
                    showStatus: showStatus,
                    onTap: open,
                    onToggleSave: onToggleSave,
                  )
                : ListingCard(
                    key: ValueKey(item.id),
                    listing: item,
                    showStatus: showStatus,
                    onTap: open,
                    onToggleSave: onToggleSave,
                  );
          },
        );
      },
    );
    if (widget.admin) return list;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-${kind.api}',
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: Text(switch (kind) {
          ListingKind.jobs => 'Post a job',
          ListingKind.business => 'Add business',
          ListingKind.events => 'Create event',
        }),
      ),
      body: list,
    );
  }

  Future<void> _create() async {
    final saved = await context.push<bool>(AppRoutes.newListing(widget.kind));
    if (saved == true && mounted) {
      context.showSnack(tr('Submitted — an admin will review it before it goes live.'));
      _query.setScope(ListingScope.mine);
      ref.invalidate(listingListProvider(widget.kind));
    }
  }
}

/// Quick filter chips per module.
class _Filters extends ConsumerWidget {
  const _Filters({required this.kind, this.admin = false});

  final ListingKind kind;

  /// Admin lists also filter by moderation status.
  final bool admin;

  static const jobTypes = ['Full-time', 'Part-time', 'Contract', 'Freelance', 'Internship', 'Temporary'];
  static const workModes = ['Remote', 'Hybrid', 'On-site'];
  static const eventModes = ['Offline', 'Online', 'Hybrid'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(listingQueryProvider(kind)).filters;
    final q = ref.read(listingQueryProvider(kind).notifier);

    Widget chipRow(String key, List<(String value, String label)> options, {bool allowNone = true}) =>
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (value, label) in options)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(tr(label)),
                    selected: filters[key] == value,
                    onSelected: (on) => q.setFilter(key, on || !allowNone ? value : null),
                  ),
                ),
            ],
          ),
        );

    final adminStatus = admin
        ? chipRow('approvalStatus', const [
            ('APPROVED', 'Approved'),
            ('PENDING', 'Pending approval'),
            ('NEEDS_INFO', 'Needs more info'),
            ('REJECTED', 'Rejected'),
          ])
        : const SizedBox.shrink();
    final body = switch (kind) {
      ListingKind.jobs => Column(
          children: [
            chipRow('jobType', [for (final t in jobTypes) (t, t)]),
            chipRow('workMode', [for (final m in workModes) (m, m)]),
          ],
        ),
      ListingKind.events => Column(
          children: [
            chipRow('status', const [('upcoming', 'Upcoming'), ('completed', 'Past')], allowNone: false),
            chipRow('eventMode', [for (final m in eventModes) (m, m)]),
          ],
        ),
      ListingKind.business => ref.watch(listingCategoriesProvider(kind)).maybeWhen(
            data: (cats) => cats.isEmpty
                ? const SizedBox.shrink()
                : chipRow('categoryId', [for (final c in cats) (c.id, c.name)]),
            orElse: () => const SizedBox.shrink(),
          ),
    };
    return admin ? Column(children: [adminStatus, body]) : body;
  }
}

/// Admin Business / Jobs / Events pages (opened from "More").
class AdminListingsScreen extends ConsumerWidget {
  const AdminListingsScreen({super.key, required this.kind});

  final ListingKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(
          title: Text(tr(kind.label)),
          actions: [
            if (kind != ListingKind.jobs)
              TextButton.icon(
                onPressed: () => context.push('/admin/${kind.api}/categories'),
                icon: const Icon(Icons.category_outlined),
                label: Text(tr('Categories')),
              ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'admin-new-${kind.api}',
          onPressed: () async {
            final saved = await context.push<bool>('/admin/${kind.api}/new');
            if (saved == true && context.mounted) {
              context.showSnack(tr('Saved'));
              ref.invalidate(listingListProvider(kind));
            }
          },
          icon: const Icon(Icons.add),
          label: Text(tr('Add')),
        ),
        body: SafeArea(child: ListingsScreen(kind: kind, admin: true)),
      );
}

/// Events live under "More", so they get their own scaffold.
class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Events'))),
        body: const SafeArea(child: ListingsScreen(kind: ListingKind.events)),
      );
}
