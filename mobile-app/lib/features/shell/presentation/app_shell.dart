import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/app_logo.dart';
import 'nav_config.dart';
import 'widgets/app_nav_bar.dart';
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
    // Reels plays full-screen: no app bar (the feed draws its own top bar).
    final immersive = config.tabs[index].path == AppRoutes.reels;

    return Scaffold(
      backgroundColor: immersive ? Colors.black : null,
      appBar: immersive
          ? null
          : AppBar(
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
          if (!config.isAdmin) const MessagesButton(),
          const NotificationBell(),
          ProfileMenuButton(config: config),
          const SizedBox(width: 4),
        ],
      ),
      body: shell,
      bottomNavigationBar: AppNavBar(
        config: config,
        selectedIndex: index,
        // Re-tapping the current tab returns it to its first page.
        onTabSelected: (i) => shell.goBranch(i, initialLocation: i == index),
      ),
    );
  }
}
