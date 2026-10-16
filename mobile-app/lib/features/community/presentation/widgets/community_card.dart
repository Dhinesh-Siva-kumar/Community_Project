import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/page_accent.dart';
import '../../../../core/widgets/grid_card.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../domain/entities/community.dart';
import 'community_grid_tile.dart';

/// "Social club" list card: round avatar (with a joined check), name with
/// a private / global mark, category / Popular / Hub chips, a short
/// description, and the member / post counts beside a pill Join button.
class CommunityCard extends StatelessWidget {
  const CommunityCard({
    super.key,
    required this.community,
    required this.onTap,
    this.onToggleJoin,
    this.busy = false,
  });

  final Community community;
  final VoidCallback onTap;

  /// Null hides the button (e.g. the user created this community).
  final VoidCallback? onToggleJoin;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = PageAccent.community.of(context);
    final c = community;
    final muted = theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);

    return PremiumCard(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CommunityAvatar(community: c, size: 60, ring: scheme.surface),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: c.name),
                    if (c.isPrivate || c.isGlobal)
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 5),
                          child: Tooltip(
                            message: tr(c.visibilityLabel),
                            child: Icon(
                              c.isPrivate ? Icons.lock_outline : Icons.public,
                              size: 15,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                  ]),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
                ),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  if (c.categoryName != null)
                    AccentChip(icon: Icons.local_offer_outlined, label: c.categoryName!, color: accent),
                  if (c.memberCount > popularMemberCount)
                    AccentChip(icon: Icons.local_fire_department, label: tr('Popular'), color: AppColors.saffron),
                  if (c.isHub) AccentChip(icon: Icons.hub_outlined, label: tr('Hub'), color: const Color(0xFF6366F1)),
                ]),
              ]),
            ),
          ]),
          if (c.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(c.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted?.copyWith(height: 1.4)),
          ],
          const SizedBox(height: 12),
          Row(children: [
            Icon(Icons.people_alt_outlined, size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                [
                  '${c.memberCount} ${tr(c.memberCount == 1 ? 'member' : 'members')}',
                  if (c.postCount > 0) '${c.postCount} ${tr('posts')}',
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: muted?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (onToggleJoin != null) ...[
              const SizedBox(width: 8),
              JoinButton(joined: c.isJoined, busy: busy, onPressed: onToggleJoin!),
            ],
          ]),
        ]),
      ),
    );
  }
}

/// Compact Join (filled) / Joined (outlined) button with a busy spinner.
class JoinButton extends StatelessWidget {
  const JoinButton({super.key, required this.joined, required this.onPressed, this.busy = false, this.height = 36});

  final bool joined;
  final bool busy;
  final VoidCallback onPressed;

  /// Grid cards use 44 (the minimum comfortable touch target).
  final double height;

  @override
  Widget build(BuildContext context) {
    final size = Size(76, height);
    const padding = EdgeInsets.symmetric(horizontal: 16);
    const shape = StadiumBorder();
    final text = Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 13, fontWeight: FontWeight.w600);
    final child = busy
        ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
        : Text(tr(joined ? 'Joined' : 'Join'));
    return joined
        ? OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: size, padding: padding, textStyle: text, shape: shape),
            onPressed: busy ? null : onPressed,
            child: child,
          )
        : FilledButton(
            style: FilledButton.styleFrom(minimumSize: size, padding: padding, textStyle: text, shape: shape),
            onPressed: busy ? null : onPressed,
            child: child,
          );
  }
}
