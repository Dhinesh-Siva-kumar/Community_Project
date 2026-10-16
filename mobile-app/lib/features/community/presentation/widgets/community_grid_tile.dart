import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/theme/page_accent.dart';
import '../../../../core/widgets/grid_card.dart';
import '../../../../core/widgets/network_image_box.dart';
import '../../domain/entities/community.dart';
import 'community_card.dart';

String communityInitials(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  return words.take(2).map((w) => w.characters.first.toUpperCase()).join();
}

/// Communities with more members than this get the "Popular" badge (web rule).
const popularMemberCount = 50;

/// Profile-style grid card: a short cover with the avatar centred on its
/// edge, the name and category centred, a members | posts stat row and a
/// full-width Join / Joined button. [footer] replaces the button (e.g. the
/// creator's status and Edit / Delete on the Mine tab, admin actions).
class CommunityGridTile extends StatelessWidget {
  const CommunityGridTile({
    super.key,
    required this.community,
    required this.onTap,
    this.onToggleJoin,
    this.busy = false,
    this.footer,
  });

  final Community community;
  final VoidCallback onTap;

  /// Null hides the button (e.g. the user created this community).
  final VoidCallback? onToggleJoin;
  final bool busy;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = community;

    return GridCard(
      onTap: onTap,
      coverAspectRatio: 2.4,
      overlapAlignment: Alignment.bottomCenter,
      cover: CoverArt(
        path: c.image,
        seed: c.name,
        icon: Icons.groups_rounded,
        badges: [
          if (c.memberCount > popularMemberCount)
            CoverBadge(icon: Icons.local_fire_department, label: tr('Popular'), color: const Color(0xFFF97316)),
          if (c.isHub) CoverBadge(icon: Icons.hub_outlined, label: tr('Hub'), color: const Color(0xFF6366F1)),
        ],
        action: c.isPrivate || c.isGlobal
            ? Padding(
                padding: const EdgeInsets.all(6),
                child: Tooltip(
                  message: tr(c.visibilityLabel),
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: const BoxDecoration(color: Color(0x66000000), shape: BoxShape.circle),
                    child: Icon(c.isPrivate ? Icons.lock_outline : Icons.public, size: 14, color: Colors.white),
                  ),
                ),
              )
            : null,
      ),
      overlap: CommunityAvatar(community: c, size: 56, ring: scheme.surface),
      footer: footer ??
          (onToggleJoin == null
              ? null
              : SizedBox(
                  width: double.infinity,
                  child: JoinButton(joined: c.isJoined, busy: busy, height: 44, onPressed: onToggleJoin!),
                )),
      children: [
        Text(
          c.name,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
        ),
        if (c.categoryName != null) ...[
          const SizedBox(height: 6),
          Center(child: AccentChip(label: c.categoryName!, color: PageAccent.community.of(context))),
        ],
        if (c.description.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            c.description,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 10),
        _Stats(community: c),
      ],
    );
  }
}

/// Members | posts counts with labels, split by a hairline.
class _Stats extends StatelessWidget {
  const _Stats({required this.community});

  final Community community;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = community;
    Widget stat(int value, String label, String semantics) => Expanded(
          child: Semantics(
            label: semantics,
            excludeSemantics: true,
            child: Column(children: [
              Text('$value', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ]),
          ),
        );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        stat(c.memberCount, tr('Members'), '${c.memberCount} ${c.memberCount == 1 ? 'member' : 'members'}'),
        Container(width: 1, height: 28, color: scheme.outlineVariant),
        stat(c.postCount, tr('Posts'), '${c.postCount} posts'),
      ]),
    );
  }
}

/// Round community image, or initials on its cover gradient; a green check
/// marks communities the user has joined.
class CommunityAvatar extends StatelessWidget {
  const CommunityAvatar({super.key, required this.community, required this.size, required this.ring});

  final Community community;
  final double size;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final c = community;
    return SizedBox.square(
      dimension: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: ring, width: 3),
            gradient: coverGradient(c.name),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
          ),
          child: ClipOval(
            child: c.image == null
                ? Center(
                    child: Text(
                      communityInitials(c.name),
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * 0.34),
                    ),
                  )
                : NetworkImageBox(path: c.image, width: size, height: size, fallbackIcon: Icons.groups_outlined),
          ),
        ),
        if (c.isJoined)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: const Color(0xFF16A34A),
                shape: BoxShape.circle,
                border: Border.all(color: ring, width: 2),
              ),
              child: const Icon(Icons.check, size: 11, color: Colors.white),
            ),
          ),
      ]),
    );
  }
}
