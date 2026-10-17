import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../network/api_exception.dart';

/// Renders one dashboard section from an [AsyncValue] so a failing endpoint
/// only affects its own card: skeleton while loading, compact error with
/// retry on failure, [data] otherwise. Keeps showing stale data while a
/// refresh is in flight.
class AsyncSection<T> extends StatelessWidget {
  const AsyncSection({
    super.key,
    required this.value,
    required this.data,
    this.onRetry,
    this.skeletonHeight = 120,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;
  final double skeletonHeight;

  @override
  Widget build(BuildContext context) {
    if (value.hasValue) return data(value.requireValue);
    if (value.hasError) {
      return InlineError(message: errorMessage(value.error), onRetry: onRetry);
    }
    return SkeletonBox(height: skeletonHeight);
  }

  static String errorMessage(Object? error) =>
      error is ApiException ? error.message : 'Something went wrong.';
}

/// Small error row with a retry button, for use inside a card.
class InlineError extends StatelessWidget {
  const InlineError({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.cloud_off_outlined, size: 20, color: scheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ),
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: Text(tr('Retry'))),
      ],
    );
  }
}

/// Grey rounded placeholder shown while a section loads.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.height = 120, this.width = double.infinity});

  final double height;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tr('Loading'),
      child: Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}

/// Muted icon + text shown when a section has nothing to list.
class EmptyHint extends StatelessWidget {
  const EmptyHint({super.key, required this.message, this.icon = Icons.inbox_outlined, this.action});

  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          Icon(icon, size: 36, color: scheme.onSurfaceVariant),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}
