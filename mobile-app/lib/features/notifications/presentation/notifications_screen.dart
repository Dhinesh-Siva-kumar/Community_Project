import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/paged_list.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../domain/notifications_repository.dart';
import 'notification_display.dart';
import 'notifications_providers.dart';

/// Full notifications list (both roles): All / Unread, mark read, tap to open.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _unreadOnly = false;

  Future<void> _markAllRead() async {
    try {
      await ref.read(notificationsListProvider.notifier).markAllRead();
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  void _open(AppNotification n) {
    if (!n.isRead) {
      unawaited(
        ref.read(notificationsListProvider.notifier).markRead(n.id).catchError((Object _) {}),
      );
    }
    final isAdmin = ref.read(currentUserProvider)?.isAdmin ?? false;
    final route = NotificationDisplay.route(n.type, n.relatedEntityId, isAdmin: isAdmin);
    if (route == null) return;
    // Approval is a tab of the admin shell: switch to it rather than stacking.
    route.startsWith('/admin/') ? context.go(route) : unawaited(context.push(route));
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread =
        ref.watch(notificationsListProvider).value?.items.any((n) => !n.isRead) ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Notifications')),
        actions: [
          TextButton(
            onPressed: hasUnread ? _markAllRead : null,
            child: Text(tr('Mark all read')),
          ),
        ],
      ),
      body: SafeArea(
        child: PagedListView<AppNotification>(
          provider: notificationsListProvider,
          separator: 4,
          emptyIcon: Icons.notifications_none,
          emptyMessage: _unreadOnly ? "You're all caught up." : 'No notifications yet.',
          filter: _unreadOnly ? (n) => !n.isRead : null,
          header: Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(tr('All')),
                selected: !_unreadOnly,
                onSelected: (_) => setState(() => _unreadOnly = false),
              ),
              ChoiceChip(
                label: Text(tr('Unread')),
                selected: _unreadOnly,
                onSelected: (_) => setState(() => _unreadOnly = true),
              ),
            ],
          ),
          itemBuilder: (context, n) => NotificationTile(notification: n, onTap: () => _open(n)),
        ),
      ),
    );
  }
}

class NotificationTile extends StatelessWidget {
  const NotificationTile({super.key, required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final theme = Theme.of(context);
    final color = NotificationDisplay.color(n.type);

    return Material(
      color: n.isRead ? Colors.transparent : theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: color.withValues(alpha: 0.15),
                child: Icon(NotificationDisplay.icon(n.type), size: 18, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.message,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: n.isRead ? FontWeight.w400 : FontWeight.w600,
                      ),
                    ),
                    if (n.createdAt != null)
                      Text(
                        timeAgo(n.createdAt!),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              if (!n.isRead)
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 6),
                  child: Semantics(
                    label: tr('Unread'),
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
