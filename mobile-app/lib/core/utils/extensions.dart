import 'package:flutter/material.dart';

extension SnackBarX on BuildContext {
  void showSnack(String message, {bool error = false}) {
    final scheme = Theme.of(this).colorScheme;
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? scheme.error : null,
        ),
      );
  }
}

extension DurationX on Duration {
  /// `4:05` style countdown text.
  String get mmss {
    final m = inMinutes;
    final s = inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
