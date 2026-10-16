import 'package:flutter/material.dart';

import 'network_image_box.dart';
import 'premium_card.dart';

/// Cover gradients for items without an image — picked from a seed (usually
/// the name) so an item always gets the same one (like the web's
/// getCoverGradient).
const _coverGradients = [
  [Color(0xFF6366F1), Color(0xFF8B5CF6)],
  [Color(0xFF0EA5E9), Color(0xFF2563EB)],
  [Color(0xFF14B8A6), Color(0xFF0D9488)],
  [Color(0xFFF59E0B), Color(0xFFEA580C)],
  [Color(0xFFEC4899), Color(0xFFDB2777)],
  [Color(0xFF22C55E), Color(0xFF15803D)],
  [Color(0xFFF43F5E), Color(0xFF9333EA)],
];

LinearGradient coverGradient(String seed) {
  final i = seed.codeUnits.fold<int>(0, (a, c) => a + c) % _coverGradients.length;
  return LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: _coverGradients[i]);
}

/// Grid columns for a content [width]: 2 on phones, 3 on tablets, 1 on very
/// small screens. Pass to `PagedListView.gridColumns`.
int gridColumnsFor(double width) => width >= 560 ? 3 : (width >= 300 ? 2 : 1);

/// Card shell for grid views: a [cover] (2:1 by default), an optional [overlap] widget
/// (avatar / logo) half over the cover, the [children] and a [footer]
/// pinned to the bottom so cards in a row line up.
class GridCard extends StatelessWidget {
  const GridCard({
    super.key,
    required this.cover,
    required this.children,
    required this.onTap,
    this.overlap,
    this.footer,
    this.semanticLabel,
    this.coverAspectRatio = 2,
    this.overlapAlignment = Alignment.bottomLeft,
  });

  final Widget cover;
  final double coverAspectRatio;

  /// Bottom-left (logos) or bottom-center (profile-style cards).
  final Alignment overlapAlignment;
  final Widget? overlap;
  final List<Widget> children;
  final Widget? footer;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      onTap: onTap,
      radius: 20,
      semanticLabel: semanticLabel,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(aspectRatio: coverAspectRatio, child: cover),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, overlap == null ? 10 : 0, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (overlap != null) ...[
                // Half of it overlaps the cover above.
                Align(alignment: overlapAlignment, heightFactor: 0.5, child: overlap),
                const SizedBox(height: 8),
              ],
              ...children,
              const Spacer(),
              if (footer != null) ...[const SizedBox(height: 10), footer!],
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Image (or seeded gradient with a faint [icon]), a soft scrim, [badges]
/// top-left and an optional [action] (e.g. a bookmark) top-right.
class CoverArt extends StatelessWidget {
  const CoverArt({
    super.key,
    required this.path,
    required this.seed,
    required this.icon,
    this.badges = const [],
    this.action,
    this.bottomLeft,
    this.bottomRight,
  });

  final String? path;
  final String seed;
  final IconData icon;
  final List<Widget> badges;
  final Widget? action;

  /// E.g. an event's date tile.
  final Widget? bottomLeft;

  /// E.g. a category badge.
  final Widget? bottomRight;

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      if (path == null || path!.isEmpty)
        DecoratedBox(
          decoration: BoxDecoration(gradient: coverGradient(seed)),
          child: Align(
            alignment: const Alignment(0.85, 0.2),
            child: Icon(icon, size: 56, color: Colors.white.withValues(alpha: 0.22)),
          ),
        )
      else
        NetworkImageBox(path: path, fallbackIcon: icon),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x40000000), Color(0x00000000), Color(0x59000000)],
            stops: [0, 0.45, 1],
          ),
        ),
      ),
      if (badges.isNotEmpty)
        Positioned(
          left: 8,
          top: 8,
          right: action == null ? 8 : 52,
          child: Wrap(spacing: 4, runSpacing: 4, children: badges),
        ),
      if (action != null) Positioned(right: 2, top: 2, child: action!),
      if (bottomLeft != null) Positioned(left: 10, bottom: 10, child: bottomLeft!),
      if (bottomRight != null)
        Positioned(right: 8, bottom: 8, left: 64, child: Align(alignment: Alignment.bottomRight, child: bottomRight!)),
    ]);
  }
}

/// Solid pill on a cover ("Popular", "Closing soon", ...).
class CoverBadge extends StatelessWidget {
  const CoverBadge({super.key, required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 1))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 12, color: Colors.white), const SizedBox(width: 3)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      );
}

/// Round translucent icon button for a cover (48 px touch target).
class CoverIconButton extends StatelessWidget {
  const CoverIconButton({super.key, required this.icon, required this.tooltip, required this.onPressed, this.color});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(backgroundColor: const Color(0x73000000), minimumSize: const Size(40, 40)),
        icon: Icon(icon, size: 20, color: color ?? Colors.white),
      );
}

/// Small rounded "icon + text" fact (members, salary, mode, ...).
class InfoPill extends StatelessWidget {
  const InfoPill({super.key, required this.icon, required this.label, this.semantics, this.color});

  final IconData icon;
  final String label;

  /// Screen-reader text when [label] alone is just a number.
  final String? semantics;

  /// Accent colour (defaults to the muted text colour).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = color ?? scheme.onSurfaceVariant;
    final pill = Container(
      constraints: const BoxConstraints(maxWidth: 160),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color == null ? scheme.surfaceContainerHighest : color!.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: fg),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg),
          ),
        ),
      ]),
    );
    return semantics == null ? pill : Semantics(label: semantics, excludeSemantics: true, child: pill);
  }
}

/// One muted line with a leading icon (location, date, company...).
class IconLine extends StatelessWidget {
  const IconLine({super.key, required this.icon, required this.text, this.color, this.maxLines = 1});

  final IconData icon;
  final String text;
  final Color? color;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = color ?? theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 13, color: fg)),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: fg),
          ),
        ),
      ]),
    );
  }
}

/// Soft accent-tinted label chip (category, job type, ...).
class AccentChip extends StatelessWidget {
  const AccentChip({super.key, required this.label, required this.color, this.icon, this.solid = false});

  final String label;
  final Color color;
  final IconData? icon;

  /// Filled with [color] and white text instead of a tint.
  final bool solid;

  @override
  Widget build(BuildContext context) {
    // Dark text on light (dark-theme) accents keeps solid chips readable.
    final fg = !solid ? color : (color.computeLuminance() > 0.3 ? const Color(0xFF1C1917) : Colors.white);
    return Container(
      constraints: const BoxConstraints(maxWidth: 180),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: solid ? color : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg, fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }
}

/// Initials of the first two words ("Raja Travels" → "RT").
String initialsOf(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  return words.take(2).map((w) => w.characters.first.toUpperCase()).join();
}

/// Company / business logo in a rounded square: the image, or initials on the
/// item's seeded gradient. [ring] adds a surface border + shadow for logos
/// that overlap a cover.
class LogoTile extends StatelessWidget {
  const LogoTile({
    super.key,
    required this.path,
    required this.seed,
    required this.icon,
    this.size = 48,
    this.ring = false,
  });

  final String? path;
  final String seed;
  final IconData icon;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inner = BorderRadius.circular(size * 0.26);
    final Widget content = path == null || path!.isEmpty
        ? DecoratedBox(
            decoration: BoxDecoration(gradient: coverGradient(seed), borderRadius: inner),
            child: Center(
              child: Text(
                initialsOf(seed),
                textScaler: TextScaler.noScaling,
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * 0.34),
              ),
            ),
          )
        : NetworkImageBox(path: path, borderRadius: inner, fallbackIcon: icon);
    return Container(
      width: size,
      height: size,
      decoration: ring
          ? BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(size * 0.3),
              border: Border.all(color: scheme.surface, width: 3),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
            )
          : null,
      child: content,
    );
  }
}

/// Round tinted icon button for quick actions on a card (call, map, ...).
/// Its own 44 px tap target, so it doesn't open the card.
class RoundAction extends StatelessWidget {
  const RoundAction({super.key, required this.icon, required this.tooltip, required this.color, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: color.withValues(alpha: 0.12),
          foregroundColor: color,
          minimumSize: const Size(44, 44),
          fixedSize: const Size(44, 44),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: Icon(icon, size: 20),
      );
}
