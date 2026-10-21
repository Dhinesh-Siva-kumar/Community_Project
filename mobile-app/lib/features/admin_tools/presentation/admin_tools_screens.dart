import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/dashboard_list_view.dart';
import '../../../core/widgets/paged_list.dart';
import '../data/admin_tools_repository.dart';
import 'admin_tools_controllers.dart';
import 'admin_user_screens.dart';

/// Search box + single-select filter chips, used above the admin lists.
class _SearchAndChips extends ConsumerStatefulWidget {
  const _SearchAndChips({required this.provider, required this.hint, required this.options});

  final NotifierProvider<AdminFilterController, AdminFilter> provider;
  final String hint;
  final List<(String? value, String label)> options;

  @override
  ConsumerState<_SearchAndChips> createState() => _SearchAndChipsState();
}

class _SearchAndChipsState extends ConsumerState<_SearchAndChips> {
  late final _c = TextEditingController(text: ref.read(widget.provider).search);
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(widget.provider).filter;
    final notifier = ref.read(widget.provider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _c,
          onChanged: (v) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 350), () => notifier.setSearch(v));
          },
          decoration: InputDecoration(hintText: widget.hint, prefixIcon: const Icon(Icons.search), isDense: true),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (value, label) in widget.options)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(tr(label)),
                    selected: current == value,
                    onSelected: (_) => notifier.setFilter(value),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

EdgeInsets _listPadding(BoxConstraints c) {
  final side = ((c.maxWidth - DashboardListView.maxWidth) / 2).clamp(16.0, double.infinity);
  return EdgeInsets.fromLTRB(side, 12, side, 24);
}

// ── Users ───────────────────────────────────────────────────────────────────

/// Admin Users tab: search, status + role / joined / sort filters, add user,
/// per-user actions and the detail page.
class AdminUsersScreen extends ConsumerWidget {
  const AdminUsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final extra = ref.watch(userSheetFiltersProvider);
    return LayoutBuilder(
      builder: (context, constraints) => PagedListView<AdminUser>(
        provider: adminUsersProvider,
        padding: _listPadding(constraints),
        separator: 4,
        emptyIcon: Icons.person_search_outlined,
        emptyMessage: tr('No users match.'),
        header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: Badge(
                  isLabelVisible: extra.isNotEmpty,
                  label: Text('${extra.length}'),
                  child: const Icon(Icons.tune),
                ),
                label: Text(tr('Filters')),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => const UserFilterSheet(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.person_add_alt),
                label: Text(tr('Add user')),
                onPressed: () => context.push(AppRoutes.adminNewUser),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          _SearchAndChips(
            provider: userFilterProvider,
            hint: tr('Search name, username, email, phone'),
            options: const [(null, 'All'), ('active', 'Active'), ('blocked', 'Blocked'), ('trusted', 'Trusted')],
          ),
        ]),
        itemBuilder: (context, u) => Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            onTap: () => context.push(AppRoutes.adminUserDetail(u.id)),
            leading: AppAvatar(name: u.name, imagePath: u.avatar),
            title: Row(
              children: [
                Flexible(child: Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (u.isTrusted) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.verified, size: 16, color: AppColors.primaryDarker),
                ],
              ],
            ),
            subtitle: Text(
              [
                '@${u.userName}',
                if (u.isAdmin) tr('Admin'),
                if (u.isBlocked) tr('Blocked'),
                ?u.email,
                if (u.createdAt != null) tr('joined ${timeAgo(u.createdAt!)}'),
              ].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: u.isBlocked ? theme.colorScheme.error : null),
            ),
            trailing: u.isAdmin
                ? null
                : PopupMenuButton<String>(
                    tooltip: tr('Actions'),
                    onSelected: (a) async {
                      if (await runUserAction(context, ref, u, a)) {
                        ref.read(adminUsersProvider.notifier).applied(u, a);
                      }
                    },
                    itemBuilder: (_) => userActionItems(u),
                  ),
          ),
        ),
      ),
    );
  }
}
