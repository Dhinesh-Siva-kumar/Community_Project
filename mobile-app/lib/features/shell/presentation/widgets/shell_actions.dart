import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../chat/presentation/chat_providers.dart';
import '../../../notifications/presentation/notifications_providers.dart';
import '../nav_config.dart';

/// App-bar Messages shortcut with the unread chat count (hidden on error / zero).
class MessagesButton extends ConsumerWidget {
  const MessagesButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(chatUnreadProvider).value ?? 0;
    return IconButton(
      tooltip: count > 0 ? tr('Messages ($count unread)') : tr('Messages'),
      onPressed: () => context.push(AppRoutes.messages),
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
                      tr('Administrator'),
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
          Container(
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
        ],
      ),
    );
  }
}

/// Bottom sheet behind the "More" tab: a grid of tiles in the brand palette
/// (the page you are on is highlighted) plus Logout.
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
        builder: (_) => MoreSheet(config: config, currentPath: currentPath),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('More'), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, c) {
                const gap = 12.0;
                final width = (c.maxWidth - gap * 2) / 3;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final item in config.more)
                      SizedBox(
                        width: width,
                        child: _MoreTile(
                          item: item,
                          active: currentPath.isNotEmpty && currentPath.startsWith(item.path),
                          onTap: () {
                            Navigator.of(context).pop();
                            unawaited(context.push(item.path));
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            Material(
              color: scheme.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.of(context).pop();
                  unawaited(ref.read(authControllerProvider.notifier).logout());
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.logout_rounded, color: scheme.error, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        tr('Logout'),
                        style: theme.textTheme.titleSmall?.copyWith(color: scheme.error, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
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
  const _MoreTile({required this.item, required this.active, required this.onTap});

  final MoreItem item;
  final bool active;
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
            padding: EdgeInsets.fromLTRB(8, active ? 12 : 14, 8, active ? 10 : 12),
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
                  child: Icon(item.icon, size: 24, color: active ? AppColors.onPrimary : AppColors.primaryDarker),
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
