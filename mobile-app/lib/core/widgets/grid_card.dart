import 'package:flutter/material.dart';

import 'network_image_box.dart';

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

/// Card shell for grid views: a 2:1 [cover], an optional [overlap] widget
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
  });

  final Widget cover;
  final Widget? overlap;
  final List<Widget> children;
  final Widget? footer;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: semanticLabel,
      button: true,
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AspectRatio(aspectRatio: 2, child: cover),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, overlap == null ? 10 : 0, 12, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (overlap != null) ...[
                    // Half of it overlaps the cover above.
                    Align(alignment: Alignment.bottomLeft, heightFactor: 0.5, child: overlap),
                    const SizedBox(height: 8),
                  ],
                  ...children,
                  const Spacer(),
                  if (footer != null) ...[const SizedBox(height: 10), footer!],
                ]),
              ),
            ),
          ]),
        ),
      ),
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
  });

  final String? path;
  final String seed;
  final IconData icon;
  final List<Widget> badges;
  final Widget? action;

  /// E.g. an event's date tile.
  final Widget? bottomLeft;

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
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
