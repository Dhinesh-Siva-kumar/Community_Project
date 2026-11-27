import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/account_safety.dart';
import '../../profile/presentation/profile_controllers.dart';
import 'chat_providers.dart';

/// Chat settings, opened from the gear on the Messages page: who can message
/// you, online / last-seen visibility, message notifications, message requests
/// and blocked people. Same server settings as Profile > Settings (and the web
/// Messages settings panel), so they never disagree.
class ChatSettingsScreen extends ConsumerWidget {
  const ChatSettingsScreen({super.key});

  /// Muting this notification type silences chat pushes (server: `pushIncoming`).
  static const _chatPush = 'CHAT_MESSAGE';

  Future<void> _run(BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final profile = ref.watch(profileProvider);
    final prefs = ref.watch(preferencesProvider);
    final blocked = ref.watch(blockedMembersProvider);
    final requests = ref.watch(chatRequestCountProvider).value ?? 0;

    Widget label(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
          child: Text(
            tr(text).toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: .6, color: muted),
          ),
        );

    Widget hint(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
          child: Text(tr(text), style: theme.textTheme.bodySmall?.copyWith(color: muted)),
        );

    return Scaffold(
      appBar: AppBar(title: Text(tr('Chat settings'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            label('Privacy'),
            AsyncSection<UserProfile>(
              value: profile,
              onRetry: () => ref.invalidate(profileProvider),
              data: (p) => Column(children: [
                SwitchListTile(
                  secondary: const Icon(Icons.chat_bubble_outline),
                  title: Text(tr('Allow chats')),
                  subtitle: Text(tr(p.chatAllowed
                      ? 'Anyone can message you'
                      : "You're hidden from member search and nobody can message you")),
                  value: p.chatAllowed,
                  onChanged: (on) =>
                      unawaited(_run(context, () => ref.read(profileProvider.notifier).setChatAllowed(on))),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.circle, color: Colors.green, size: 16),
                  title: Text(tr("Show when I'm online")),
                  subtitle: Text(tr(p.showPresence
                      ? "Others can see when you're online or when you were last active"
                      : "Your online status and last seen are hidden — and you won't see anyone else's either")),
                  value: p.showPresence,
                  onChanged: (on) =>
                      unawaited(_run(context, () => ref.read(profileProvider.notifier).setShowPresence(on))),
                ),
              ]),
            ),
            label('Notifications'),
            AsyncSection<NotificationPreferences>(
              value: prefs,
              onRetry: () => ref.invalidate(preferencesProvider),
              data: (p) {
                final on = !p.mutedTypes.contains(_chatPush);
                return SwitchListTile(
                  secondary: const Icon(Icons.notifications_outlined),
                  title: Text(tr('Message notifications')),
                  subtitle: Text(tr(on
                      ? "You get a notification for new messages when you're away."
                      : "New messages arrive silently. You'll still see them in Messages.")),
                  value: on,
                  onChanged: (v) => unawaited(_run(
                    context,
                    () => ref.read(preferencesProvider.notifier).apply(p.copyWith(
                          mutedTypes: v ? p.mutedTypes.difference({_chatPush}) : {...p.mutedTypes, _chatPush},
                        )),
                  )),
                );
              },
            ),
            hint("To silence one person only, use Mute in that chat's menu."),
            label('Message requests'),
            ListTile(
              leading: const Icon(Icons.mark_email_unread_outlined),
              title: Text(tr('Message requests')),
              subtitle: Text(tr("Messages from people you haven't chatted with yet. Accept, decline or block them.")),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (requests > 0) Badge(label: Text('$requests')),
                const Icon(Icons.chevron_right),
              ]),
              onTap: () {
                ref.read(inboxRequestsJumpProvider.notifier).jump();
                Navigator.of(context).pop();
              },
            ),
            label('Blocked members'),
            blocked.when(
              loading: () => const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
              error: (e, _) => ListTile(
                title: Text(AsyncSection.errorMessage(e)),
                trailing: TextButton(
                  onPressed: () => ref.invalidate(blockedMembersProvider),
                  child: Text(tr('Retry')),
                ),
              ),
              data: (list) => Column(children: [
                if (list.isEmpty) ListTile(title: Text(tr("You haven't blocked anyone."))),
                for (final m in list.take(3))
                  ListTile(
                    leading: AppAvatar(name: m.displayName, imagePath: m.avatar),
                    title: Text(m.displayName),
                    subtitle: Text('@${m.userName}'),
                  ),
                if (list.isNotEmpty)
                  ListTile(
                    title: Text(tr('Manage blocked members')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const BlockedUsersScreen()),
                    ),
                  ),
              ]),
            ),
            hint("Blocked people can't message you or see when you're online. "
                'You can block someone from the menu in your chat with them.'),
          ],
        ),
      ),
    );
  }
}
