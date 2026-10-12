import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/widgets/network_image_box.dart';
import '../../domain/entities/community.dart';

/// List card: image, name, category, counts and a Join / Joined button.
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
    final c = community;
    final muted = theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);

    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NetworkImageBox(
                path: c.image,
                width: 60,
                height: 60,
                borderRadius: BorderRadius.circular(12),
                fallbackIcon: Icons.groups_outlined,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (c.categoryName != null) Text(c.categoryName!, style: muted),
                    const SizedBox(height: 2),
                    Text(
                      [
                        '${c.memberCount} ${c.memberCount == 1 ? 'member' : 'members'}',
                        if (c.postCount > 0) '${c.postCount} posts',
                        c.visibilityLabel,
                      ].join(' · '),
                      style: muted,
                    ),
                    if (c.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(c.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                  ],
                ),
              ),
              if (onToggleJoin != null) ...[
                const SizedBox(width: 8),
                JoinButton(joined: c.isJoined, busy: busy, onPressed: onToggleJoin!),
              ],
            ],
          ),
        ),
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
    const padding = EdgeInsets.symmetric(horizontal: 12);
    const text = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
    final child = busy
        ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
        : Text(tr(joined ? 'Joined' : 'Join'));
    return joined
        ? OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: size, padding: padding, textStyle: text),
            onPressed: busy ? null : onPressed,
            child: child,
          )
        : FilledButton(
            style: FilledButton.styleFrom(minimumSize: size, padding: padding, textStyle: text),
            onPressed: busy ? null : onPressed,
            child: child,
          );
  }
}
