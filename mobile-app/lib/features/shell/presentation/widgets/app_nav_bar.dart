import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../admin_dashboard/presentation/controllers/admin_dashboard_providers.dart';
import '../nav_config.dart';
import 'shell_actions.dart';

/// The bottom navigation used by the shell *and* by pages opened from the
/// More sheet (which show "More" as the active tab). Tabs in the brand
/// palette: the active one sits on a soft amber pill with a dark-amber icon
/// and bold label.
class AppNavBar extends ConsumerWidget {
  const AppNavBar({super.key, required this.config, required this.selectedIndex, required this.onTabSelected});

  final NavConfig config;

  /// `config.tabs.length` selects "More".
  final int selectedIndex;

  /// Called for real tabs only; "More" always opens the More sheet.
  final ValueChanged<int> onTabSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final approvalCount = config.isAdmin ? ref.watch(approvalPendingCountProvider).value ?? 0 : 0;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7))),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, -2)),
        ],
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: scheme.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          height: 68,
          // The selected icon draws its own gradient pill (see _ActivePill).
          indicatorColor: Colors.transparent,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          iconTheme: WidgetStateProperty.resolveWith(
            (s) => IconThemeData(
              size: 24,
              color: s.contains(WidgetState.selected) ? AppColors.amber900 : AppColors.stone500,
            ),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (s) => theme.textTheme.labelSmall?.copyWith(
              fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
              color: s.contains(WidgetState.selected) ? AppColors.amber900 : AppColors.stone500,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: (i) {
            if (i == config.tabs.length) {
              unawaited(MoreSheet.show(context, config, currentPath: GoRouterState.of(context).uri.path));
            } else {
              onTabSelected(i);
            }
          },
          destinations: [
            for (final tab in config.tabs)
              NavigationDestination(
                icon: _withBadge(tab, approvalCount, Icon(tab.icon)),
                selectedIcon: _withBadge(tab, approvalCount, _ActivePill(icon: tab.selectedIcon)),
                label: tr(tab.label),
              ),
            NavigationDestination(
              icon: const Icon(Icons.grid_view_outlined),
              selectedIcon: const _ActivePill(icon: Icons.grid_view_rounded),
              label: tr('More'),
            ),
          ],
        ),
      ),
    );
  }

  /// Red dot on the admin Approval tab while anything is pending.
  static Widget _withBadge(ShellTab tab, int approvalCount, Widget icon) =>
      tab.label == 'Approval' && approvalCount > 0 ? Badge(label: Text(tr('$approvalCount')), child: icon) : icon;
}

/// Selected tab icon on a brand-gradient pill with a soft glow.
class _ActivePill extends StatelessWidget {
  const _ActivePill({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 56,
    height: 32,
    decoration: BoxDecoration(
      gradient: AppColors.brandGradient,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(color: AppColors.saffron.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4)),
      ],
    ),
    child: Icon(icon, size: 22, color: AppColors.onPrimary),
  );
}

/// Wraps a page opened from the More sheet so it keeps the bottom
/// navigation, with "More" active. Tabs jump back into the shell; More
/// re-opens the sheet with this page highlighted. Hidden while the keyboard
/// is up so forms keep their space.
class MorePageFrame extends StatelessWidget {
  const MorePageFrame({super.key, required this.config, required this.child});

  final NavConfig config;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      // The page's own Scaffold handles the keyboard.
      resizeToAvoidBottomInset: false,
      body: child,
      bottomNavigationBar: keyboardOpen
          ? null
          : AppNavBar(
              config: config,
              selectedIndex: config.tabs.length,
              onTabSelected: (i) => context.go(config.tabs[i].path),
            ),
    );
  }
}
