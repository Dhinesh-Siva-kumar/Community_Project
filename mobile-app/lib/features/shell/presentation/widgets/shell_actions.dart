import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../admin_tools/presentation/admin_reports_screen.dart' show adminPendingReportsProvider;
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../chat/presentation/chat_providers.dart';
import '../../../notifications/presentation/notifications_providers.dart';
import '../../../reels/presentation/admin/admin_reels_screen.dart' show adminPendingReelsProvider;
import '../nav_config.dart';

/// App-bar Messages shortcut with the unread chat count (hidden on error / zero).
class MessagesButton extends ConsumerWidget {
  const MessagesButton({super.key, required this.config});

  /// Which shell this sits in — admins have their own copy of the inbox.
  final NavConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(chatUnreadProvider).value ?? 0;
    return IconButton(
      tooltip: count > 0 ? tr('Messages ($count unread)') : tr('Messages'),
      onPressed: () => context.push(config.isAdmin ? AppRoutes.adminMessages : AppRoutes.messages),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        child: const Icon(Icons.chat_bubble_outline),
      ),
    );
  }
}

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

/// Avatar (with a brand-gradient ring) that opens the account card.
class ProfileMenuButton extends ConsumerWidget {
  const ProfileMenuButton({super.key, required this.config});

  final NavConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SizedBox.shrink();

    return Tooltip(
      message: tr('Account'),
      child: InkResponse(
        radius: 24,
        onTap: () => _AccountCard.show(context, config),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
            child: Container(
              padding: const EdgeInsets.all(1.5),
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, shape: BoxShape.circle),
              child: AppAvatar(name: user.displayName, imagePath: user.avatar, size: 32),
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating account card under the avatar: who is signed in, quick links,
/// the language switch and Logout.
class _AccountCard extends ConsumerWidget {
  const _AccountCard({required this.config});

  final NavConfig config;

  static Future<void> show(BuildContext context, NavConfig config) => showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: tr('Close'),
    barrierColor: Colors.black.withValues(alpha: 0.18),
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (_, _, _) => _AccountCard(config: config),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          alignment: Alignment.topRight,
          scale: Tween(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final top = MediaQuery.paddingOf(context).top + kToolbarHeight - 6;

    void go(String path) {
      Navigator.of(context).pop();
      unawaited(context.push(path));
    }

    return Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, top, 10, 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Material(
            color: scheme.surface,
            elevation: 12,
            shadowColor: Colors.black38,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _AccountHeader(user: user),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                  child: Column(
                    children: [
                      _MenuRow(
                        icon: Icons.person_rounded,
                        color: AppColors.primaryDarker,
                        title: tr('Profile'),
                        subtitle: tr('View and edit your details'),
                        onTap: () => go(config.profilePath),
                      ),
                      if (!config.isAdmin)
                        _MenuRow(
                          icon: Icons.article_rounded,
                          color: AppColors.primaryDarker,
                          title: tr('My posts'),
                          subtitle: tr('Everything you have shared'),
                          onTap: () => go(AppRoutes.myPosts),
                        ),
                      const _LanguageRow(),
                    ],
                  ),
                ),
                Divider(height: 1, color: scheme.outlineVariant),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: _MenuRow(
                    icon: Icons.logout_rounded,
                    color: scheme.error,
                    title: tr('Logout'),
                    danger: true,
                    onTap: () {
                      Navigator.of(context).pop();
                      unawaited(ref.read(authControllerProvider.notifier).logout());
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Soft amber band with the avatar, name and handle.
class _AccountHeader extends StatelessWidget {
  const _AccountHeader({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryLight, Color(0xFFFFEDD5)],
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: AppAvatar(name: user.displayName, imagePath: user.avatar, size: 48),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: AppColors.stone900),
                ),
                Text(
                  '@${user.userName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.stone600),
                ),
                if (user.isAdmin) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradient,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      user.isSuperAdmin ? tr('Super Admin') : tr('Administrator'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.onPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Icon tile + title (+ subtitle) + chevron.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.danger = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: danger ? scheme.error : null,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
            if (!danger) Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// "Language" row with an English | தமிழ் segmented switch.
class _LanguageRow extends ConsumerWidget {
  const _LanguageRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lang = ref.watch(languageProvider);

    Widget option(AppLanguage value, String label) {
      final active = lang == value;
      return Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: active
              ? null
              : () {
                  // The whole app rebuilds in the new language; close first.
                  Navigator.of(context).pop();
                  ref.read(languageProvider.notifier).toggle();
                },
          child: Container(
            height: 30,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              gradient: active ? AppColors.brandGradient : null,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: active ? AppColors.onPrimary : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.translate_rounded, size: 20, color: AppColors.primaryDarker),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(tr('Language'), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          // Shrinks on narrow phones with large text instead of overflowing.
          Flexible(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [option(AppLanguage.en, 'English'), option(AppLanguage.ta, 'தமிழ்')],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet behind the "More" tab: an account card, the pages grouped
/// under section headings (the page you are on is highlighted, unread /
/// pending counts as badges), then Language and Log out.
class MoreSheet extends ConsumerWidget {
  const MoreSheet({super.key, required this.config, this.currentPath = ''});

  final NavConfig config;

  /// Location when the sheet was opened, to highlight the active page.
  final String currentPath;

  static Future<void> show(BuildContext context, NavConfig config, {String currentPath = ''}) =>
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => MoreSheet(config: config, currentPath: currentPath),
      );

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final scheme = Theme.of(context).colorScheme;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(Icons.logout_rounded, color: scheme.error),
        title: Text(tr('Log out?')),
        content: Text(tr('You can sign back in any time.')),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(tr('Log out')),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    Navigator.of(context).pop();
    unawaited(ref.read(authControllerProvider.notifier).logout());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final user = ref.watch(currentUserProvider);

    // Counts on tiles: unread chats (members), reels waiting / open reports (admins).
    bool has(String path) => config.more.any((i) => i.path == path);
    final badges = <String, int>{
      if (has(AppRoutes.messages)) AppRoutes.messages: ref.watch(chatUnreadProvider).value ?? 0,
      if (has(AppRoutes.adminReels)) AppRoutes.adminReels: ref.watch(adminPendingReelsProvider).value ?? 0,
      if (has(AppRoutes.adminReports)) AppRoutes.adminReports: ref.watch(adminPendingReportsProvider).value ?? 0,
    };

    // Sections in the order the items are listed in NavConfig.
    final sections = <String, List<MoreItem>>{};
    for (final item in config.more) {
      (sections[item.section] ??= []).add(item);
    }

    void open(String path) {
      Navigator.of(context).pop();
      unawaited(context.push(path));
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (user != null) _MoreAccountCard(user: user, onTap: () => open(config.profilePath)),
            for (final entry in sections.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                child: Semantics(
                  header: true,
                  child: Text(
                    tr(entry.key).toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
              LayoutBuilder(
                builder: (context, c) {
                  const gap = 10.0;
                  final columns = c.maxWidth >= 330 ? 4 : 3;
                  final width = (c.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final item in entry.value)
                        SizedBox(
                          width: width,
                          child: _MoreTile(
                            item: item,
                            badge: badges[item.path] ?? 0,
                            active: currentPath.isNotEmpty && currentPath.startsWith(item.path),
                            onTap: () => open(item.path),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
            const SizedBox(height: 18),
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Column(children: [
                  const _LanguageRow(),
                  Divider(height: 1, indent: 58, color: scheme.outlineVariant),
                  _MenuRow(
                    icon: Icons.logout_rounded,
                    color: scheme.error,
                    title: tr('Logout'),
                    danger: true,
                    onTap: () => _logout(context, ref),
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Top of the More sheet: who is signed in, their role, and a way into the profile.
class _MoreAccountCard extends StatelessWidget {
  const _MoreAccountCard({required this.user, required this.onTap});

  final AppUser user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final role = user.isSuperAdmin ? tr('Super Admin') : (user.isAdmin ? tr('Administrator') : tr('Member'));
    return Semantics(
      button: true,
      label: '${user.displayName}, $role. ${tr('View profile')}',
      excludeSemantics: true,
      child: Material(
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.primaryLight, Color(0xFFFFEDD5)],
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: AppAvatar(name: user.displayName, imagePath: user.avatar, size: 46),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      user.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: AppColors.stone900),
                    ),
                    Text(
                      '@${user.userName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.stone600),
                    ),
                    const SizedBox(height: 4),
                    // Own line, so long role names never squeeze the handle.
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        gradient: user.isAdmin ? AppColors.brandGradient : null,
                        color: user.isAdmin ? null : Colors.white.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        role,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(color: AppColors.onPrimary, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(width: 6),
                // "View profile" is in the semantics label; the chevron keeps small phones from overflowing.
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.7), shape: BoxShape.circle),
                  child: const Icon(Icons.chevron_right_rounded, color: AppColors.amber900),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// One tile in the More grid.
///
/// Every tile: white card, amber icon on a soft amber-gradient square, dark
/// title. The page you are on: light amber card inside a brand-gradient
/// ring, a solid gradient icon square, a bold dark-amber title and a check
/// badge in the corner.
class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.item, required this.active, required this.onTap, this.badge = 0});

  final MoreItem item;
  final bool active;

  /// Unread count shown on the icon (0 hides it).
  final int badge;
  final VoidCallback onTap;

  static const _softAmber = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.primaryLight, Color(0xFFFFEDD5)],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
      fontWeight: active ? FontWeight.w800 : FontWeight.w700,
      height: 1.2,
      color: active ? AppColors.amber900 : AppColors.stone800,
    );
    const ring = 2.0;
    const radius = 20.0;

    final card = Container(
      decoration: BoxDecoration(
        color: active ? const Color(0xFFFFFBEB) : scheme.surface,
        borderRadius: BorderRadius.circular(radius - (active ? ring : 0)),
        border: active ? null : Border.all(color: scheme.outlineVariant),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(4, active ? 12 : 14, 4, active ? 10 : 12),
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: active ? AppColors.brandGradient : _softAmber,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: AppColors.saffron.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 5),
                            ),
                          ]
                        : null,
                  ),
                  child: Badge(
                    isLabelVisible: badge > 0,
                    label: Text(badge > 99 ? '99+' : '$badge'),
                    offset: const Offset(10, -10),
                    child: Icon(item.icon, size: 24, color: active ? AppColors.onPrimary : AppColors.primaryDarker),
                  ),
                ),
                const SizedBox(height: 9),
                // Room for two lines on every tile so the grid stays even.
                SizedBox(
                  height: MediaQuery.textScalerOf(context).scale(labelStyle?.fontSize ?? 12) * 1.2 * 2,
                  child: Center(
                    child: Text(
                      tr(item.label),
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: labelStyle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Semantics(
      selected: active,
      button: true,
      value: badge > 0 ? tr('{n} unread').replaceAll('{n}', '$badge') : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (active)
            // Gradient ring: the card sits inside a gradient box.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: AppColors.brandGradient,
                borderRadius: BorderRadius.circular(radius),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.saffron.withValues(alpha: 0.22),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Padding(padding: const EdgeInsets.all(ring), child: card),
            )
          else
            card,
          if (active)
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  gradient: AppColors.brandGradient,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(Icons.check_rounded, size: 12, color: AppColors.onPrimary),
              ),
            ),
        ],
      ),
    );
  }
}
