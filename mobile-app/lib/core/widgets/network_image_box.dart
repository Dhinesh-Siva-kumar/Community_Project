import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/media_url.dart';

/// An uploaded image (`/uploads/...` or absolute URL) with a neutral
/// placeholder while loading and a fallback icon when missing or broken.
class NetworkImageBox extends ConsumerWidget {
  const NetworkImageBox({
    super.key,
    required this.path,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius = BorderRadius.zero,
    this.fallbackIcon = Icons.image_outlined,
  });

  final String? path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius borderRadius;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(mediaResolverProvider)(path);
    final scheme = Theme.of(context).colorScheme;

    Widget fallback() => ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: Center(
            child: Icon(fallbackIcon, color: scheme.onSurfaceVariant),
          ),
        );

    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: width,
        height: height,
        child: url == null
            ? fallback()
            : Image.network(
                url,
                fit: fit,
                width: width,
                height: height,
                errorBuilder: (_, _, _) => fallback(),
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : ColoredBox(color: scheme.surfaceContainerHigh),
              ),
      ),
    );
  }
}
