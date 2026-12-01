import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/utils/roles.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/dashboard_list_view.dart';
import '../../../core/widgets/paged_list.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../data/admin_tools_repository.dart';
import 'admin_broadcast_screen.dart';
import 'admin_permissions_screen.dart';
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
    final callerRole = ref.watch(currentUserProvider)?.role;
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
            const SizedBox(width: 8),
            const _UsersMoreMenu(),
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
                if (u.isAdmin) roleLabel(u.role),
                if (u.isBlocked) tr('Blocked'),
                ?u.email,
                if (u.createdAt != null) tr('joined ${timeAgo(u.createdAt!)}'),
              ].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: u.isBlocked ? theme.colorScheme.error : null),
            ),
            trailing: userActionItems(u, callerRole: callerRole).isEmpty
                ? null
                : PopupMenuButton<String>(
                    tooltip: tr('Actions'),
                    onSelected: (a) async {
                      if (await runUserAction(context, ref, u, a)) {
                        ref.read(adminUsersProvider.notifier).applied(u, a);
                      }
                    },
                    itemBuilder: (_) => userActionItems(u, callerRole: callerRole),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Send notification, Export to CSV and Role permissions — the extra tools
/// the web Users page has, behind one button.
class _UsersMoreMenu extends ConsumerStatefulWidget {
  const _UsersMoreMenu();

  @override
  ConsumerState<_UsersMoreMenu> createState() => _UsersMoreMenuState();
}

class _UsersMoreMenuState extends ConsumerState<_UsersMoreMenu> {
  bool _exporting = false;

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final file = await ref.read(adminToolsRepositoryProvider).exportUsersCsv();
      final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final name = 'users-$stamp.csv';
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      // The share sheet lets the admin save it to Files / Drive or send it on.
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(Uint8List.fromList(file.bytes), name: name, mimeType: 'text/csv')],
        fileNameOverrides: [name],
        subject: tr('Users export'),
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
      if (mounted) {
        context.showSnack(
          file.count == 1 ? tr('Exported 1 user to CSV') : tr('Exported {n} users to CSV').replaceAll('{n}', '${file.count}'),
        );
      }
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } catch (_) {
      if (mounted) context.showSnack(tr("Couldn't export users. Please try again."), error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_exporting) {
      return const SizedBox(
        width: 48,
        height: 48,
        child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    return PopupMenuButton<String>(
      tooltip: tr('More actions'),
      icon: const Icon(Icons.more_vert),
      onSelected: (a) {
        // Full-screen pages: above the tab's own app bar, not inside it.
        final nav = Navigator.of(context, rootNavigator: true);
        switch (a) {
          case 'notify':
            nav.push(MaterialPageRoute<void>(builder: (_) => const AdminBroadcastScreen()));
          case 'export':
            _export();
          case 'permissions':
            nav.push(MaterialPageRoute<void>(builder: (_) => const AdminPermissionsScreen()));
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'notify',
          child: ListTile(leading: const Icon(Icons.campaign_outlined), title: Text(tr('Send notification')), contentPadding: EdgeInsets.zero),
        ),
        // User data export is Super Admin only (and audited) on the server.
        if (ref.read(currentUserProvider)?.isSuperAdmin ?? false)
          PopupMenuItem(
            value: 'export',
            child: ListTile(leading: const Icon(Icons.download_outlined), title: Text(tr('Export all users (CSV)')), contentPadding: EdgeInsets.zero),
          ),
        PopupMenuItem(
          value: 'permissions',
          child: ListTile(leading: const Icon(Icons.admin_panel_settings_outlined), title: Text(tr('Role permissions')), contentPadding: EdgeInsets.zero),
        ),
      ],
    );
  }
}
