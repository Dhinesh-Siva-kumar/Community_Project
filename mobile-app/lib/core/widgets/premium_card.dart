import 'package:flutter/material.dart';

/// Card surface for browse lists and grids: large radius, a soft layered
/// shadow in light mode (a hairline border in dark mode, where shadows don't
/// show), an ink ripple and a slight press-in scale.
///
/// No `LayoutBuilder` inside: grid rows are measured with `IntrinsicHeight`.
class PremiumCard extends StatefulWidget {
  const PremiumCard({
    super.key,
    required this.child,
    this.onTap,
    this.radius = 20,
    this.semanticLabel,
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  final String? semanticLabel;

  /// Defaults to the theme surface.
  final Color? color;

  static const _shadow = [
    BoxShadow(color: Color(0x0F000000), blurRadius: 16, offset: Offset(0, 6)),
    BoxShadow(color: Color(0x0A000000), blurRadius: 2, offset: Offset(0, 1)),
  ];

  @override
  State<PremiumCard> createState() => _PremiumCardState();
}

class _PremiumCardState extends State<PremiumCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(widget.radius);
    final animate = !MediaQuery.of(context).disableAnimations;

    return Semantics(
      label: widget.semanticLabel,
      button: widget.onTap != null,
      child: AnimatedScale(
        scale: _pressed && animate ? 0.98 : 1,
        duration: const Duration(milliseconds: 120),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: dark ? null : PremiumCard._shadow,
          ),
          child: Material(
            color: widget.color ?? scheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: dark ? BorderSide(color: scheme.outlineVariant) : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: widget.onTap == null ? null : _setPressed,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
