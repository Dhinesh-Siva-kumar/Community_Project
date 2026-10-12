import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../notifications/presentation/notifications_providers.dart';
import '../nav_config.dart';

/// App-bar bell with the unread count (hidden on error / zero).
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(unreadNotificationCountProvider).value ?? 0;
    return IconButton(
      tooltip: count > 0 ? 'Notifications ($count unread)' : 'Notifications',
      onPressed: () => context.push(AppRoutes.notifications),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}

/// Avatar button → name/email header, Profile, Logout.
class ProfileMenuButton extends ConsumerWidget {
  const ProfileMenuButton({super.key, required this.config});

  final NavConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return PopupMenuButton<String>(
      tooltip: tr('Account'),
      position: PopupMenuPosition.under,
      onSelected: (value) {
        if (value == 'profile') unawaited(context.push(config.profilePath));
        if (value == 'logout') unawaited(ref.read(authControllerProvider.notifier).logout());
        if (value == 'language') ref.read(languageProvider.notifier).toggle();
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user.displayName, style: theme.textTheme.titleSmall),
              Text(
                user.email ?? '@${user.userName}',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'language',
          child: ListTile(
            leading: const Icon(Icons.translate),
            title: Text(ref.read(languageProvider) == AppLanguage.en ? 'தமிழ்' : 'English'),
          ),
        ),
        PopupMenuItem(
          value: 'profile',
          child: ListTile(leading: const Icon(Icons.person_outline), title: Text(tr('Profile'))),
        ),
        PopupMenuItem(
          value: 'logout',
          child: ListTile(leading: const Icon(Icons.logout), title: Text(tr('Logout'))),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: AppAvatar(name: user.displayName, imagePath: user.avatar, size: 34),
      ),
    );
  }
}

/// Bottom sheet behind the "More" tab: secondary pages plus Logout.
class MoreSheet extends ConsumerWidget {
  const MoreSheet({super.key, required this.config});

  final NavConfig config;

  static Future<void> show(BuildContext context, NavConfig config) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => MoreSheet(config: config),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in config.more)
              ListTile(
                leading: Icon(item.icon),
                title: Text(tr(item.label)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).pop();
                  unawaited(context.push(item.path));
                },
              ),
            const Divider(),
            ListTile(
              leading: Icon(Icons.logout, color: scheme.error),
              title: Text(tr('Logout'), style: TextStyle(color: scheme.error)),
              onTap: () {
                Navigator.of(context).pop();
                unawaited(ref.read(authControllerProvider.notifier).logout());
              },
            ),
          ],
        ),
      ),
    );
  }
}
