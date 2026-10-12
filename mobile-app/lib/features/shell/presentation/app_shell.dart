import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/app_logo.dart';
import '../../admin_dashboard/presentation/controllers/admin_dashboard_providers.dart';
import 'nav_config.dart';
import 'widgets/shell_actions.dart';

/// Signed-in scaffold: app bar (title, bell, account menu) and the bottom
/// navigation (role tabs + "More"). Branch screens provide only the body.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell, required this.config});

  final StatefulNavigationShell shell;
  final NavConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = shell.currentIndex;
    final approvalCount =
        config.isAdmin ? ref.watch(approvalPendingCountProvider).value ?? 0 : 0;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: index == 0
            ? const Row(
                children: [
                  AppLogo(size: 28),
                  SizedBox(width: 10),
                  Flexible(child: Text(AppConstants.appName, overflow: TextOverflow.ellipsis)),
                ],
              )
            : Text(tr(config.tabs[index].label)),
        actions: [
          if (!config.isAdmin)
            IconButton(
              tooltip: tr('Search'),
              icon: const Icon(Icons.search),
              onPressed: () => context.push(AppRoutes.search),
            ),
          const NotificationBell(),
          ProfileMenuButton(config: config),
          const SizedBox(width: 4),
        ],
      ),
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) {
          if (i == config.tabs.length) {
            unawaited(MoreSheet.show(context, config));
          } else {
            // Re-tapping the current tab returns it to its first page.
            shell.goBranch(i, initialLocation: i == index);
          }
        },
        destinations: [
          for (final tab in config.tabs)
            NavigationDestination(
              icon: _withBadge(tab, approvalCount, Icon(tab.icon)),
              selectedIcon: _withBadge(tab, approvalCount, Icon(tab.selectedIcon)),
              label: tr(tab.label),
            ),
          NavigationDestination(icon: const Icon(Icons.apps), label: tr('More')),
        ],
      ),
    );
  }

  /// Red dot on the admin Approval tab while anything is pending.
  static Widget _withBadge(ShellTab tab, int approvalCount, Widget icon) =>
      tab.label == 'Approval' && approvalCount > 0
          ? Badge(label: Text(tr('$approvalCount')), child: icon)
          : icon;
}
