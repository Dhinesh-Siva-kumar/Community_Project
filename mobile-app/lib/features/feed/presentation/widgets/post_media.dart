import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/widgets/network_image_box.dart';

/// Post images: one full-width image, or a 2-column grid of up to four with
/// a "+N" overlay. Video playback is not in this phase — a tile marks it.
class PostMedia extends StatelessWidget {
  const PostMedia({super.key, required this.images, this.video});

  final List<String> images;
  final String? video;

  static const _radius = BorderRadius.all(Radius.circular(12));

  @override
  Widget build(BuildContext context) {
    if (video != null && video!.isNotEmpty) return const _VideoTile();
    if (images.isEmpty) return const SizedBox.shrink();

    if (images.length == 1) {
      return AspectRatio(
        aspectRatio: 16 / 10,
        child: NetworkImageBox(path: images.first, borderRadius: _radius),
      );
    }

    final shown = images.take(4).toList();
    final extra = images.length - shown.length;
    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var i = 0; i < shown.length; i++)
          Stack(
            fit: StackFit.expand,
            children: [
              NetworkImageBox(path: shown[i], borderRadius: _radius),
              if (i == shown.length - 1 && extra > 0)
                DecoratedBox(
                  decoration: const BoxDecoration(color: Colors.black45, borderRadius: _radius),
                  child: Center(
                    child: Text(
                      tr('+$extra'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _VideoTile extends StatelessWidget {
  const _VideoTile();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 140,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: PostMedia._radius,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.play_circle_outline, size: 40, color: scheme.onSurfaceVariant),
          const SizedBox(height: 6),
          Text(tr('Video — open on the web to play'),
              style: TextStyle(color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
