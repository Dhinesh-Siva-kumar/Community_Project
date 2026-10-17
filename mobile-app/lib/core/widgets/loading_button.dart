import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

/// Primary button that shows a spinner and ignores taps while [loading].
class LoadingButton extends StatelessWidget {
  const LoadingButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: loading ? null : onPressed,
      child: loading
          ? Semantics(
              label: tr('Loading'),
              child: SizedBox.square(
                dimension: 22,
                // Follow the button's own foreground, whatever theme it uses.
                child: Builder(
                  builder: (context) => CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: IconTheme.of(context).color,
                  ),
                ),
              ),
            )
          : Text(label),
    );
  }
}
