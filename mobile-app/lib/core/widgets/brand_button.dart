import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../theme/app_colors.dart';

/// Primary call-to-action in the brand amber → saffron gradient with dark
/// text (WCAG AA on amber). Shows a spinner and ignores taps while
/// [loading]; fades when disabled.
class BrandButton extends StatelessWidget {
  const BrandButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  /// Optional trailing icon (e.g. an arrow).
  final IconData? icon;

  static const _radius = 18.0;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled || loading ? 1 : 0.5,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppColors.brandGradient,
          borderRadius: BorderRadius.circular(_radius),
          boxShadow: enabled && !loading
              ? [BoxShadow(color: AppColors.saffron.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))]
              : null,
        ),
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            foregroundColor: AppColors.onPrimary,
            disabledForegroundColor: AppColors.onPrimary,
            shadowColor: Colors.transparent,
            elevation: 0,
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius)),
            textStyle: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          onPressed: loading ? null : onPressed,
          child: loading
              ? Semantics(
                  label: tr('Loading'),
                  child: const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.onPrimary),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                    if (icon != null) ...[
                      const SizedBox(width: 8),
                      Icon(icon, size: 20),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
