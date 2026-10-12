import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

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

/// Grid card: cover (image or name gradient) with badges, an overlapping
/// avatar, name, category, description, member / post counts and a full
/// width Join / Joined button. [footer] replaces the button (e.g. the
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
      overlap: CommunityAvatar(community: c, size: 46, ring: scheme.surface),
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
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
        ),
        if (c.categoryName != null) IconLine(icon: Icons.local_offer_outlined, text: c.categoryName!, color: scheme.primary),
        if (c.description.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            c.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          InfoPill(
            icon: Icons.people_alt_outlined,
            label: '${c.memberCount}',
            semantics: '${c.memberCount} ${c.memberCount == 1 ? 'member' : 'members'}',
          ),
          if (c.postCount > 0)
            InfoPill(icon: Icons.article_outlined, label: '${c.postCount}', semantics: '${c.postCount} posts')
          else if (c.location?.isNotEmpty ?? false)
            InfoPill(icon: Icons.place_outlined, label: c.location!),
        ]),
      ],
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
