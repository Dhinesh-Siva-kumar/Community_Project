import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../domain/reel_fit.dart';

/// The visual surface shared by every reel player (feed, create preview,
/// admin preview): a video over its cover, fitted either edge-to-edge
/// ([ReelFitMode.cover], for sources close enough to 9:16 that cropping is
/// negligible) or whole-frame over a blurred backdrop ([ReelFitMode.contain],
/// for landscape/square sources, so none of the frame is cropped away).
///
/// Purely visual — tap handling, loading spinners, the play icon and error
/// states stay as siblings in each caller's own Stack.
class ReelVideoSurface extends StatelessWidget {
  const ReelVideoSurface({
    super.key,
    required this.video,
    this.coverUrl,
    this.width,
    this.height,
    this.focusAlignment = Alignment.center,
  });

  final VideoPlayerController? video;

  /// Shown while the video buffers, and (blurred) as the contain-mode
  /// backdrop. Null where no cover exists yet (e.g. the local, pre-upload
  /// editor preview) — contain mode then falls back to a flat background.
  final String? coverUrl;

  /// The reel's own dimensions, when known, so the fit mode (and the
  /// loading-cover's own fit) don't wait for the video to initialize. Falls
  /// back to the video's own size once it is ready.
  final int? width;
  final int? height;

  /// Where to keep the frame centered in cover mode (0..1 on each axis,
  /// matching Alignment's -1..1 range already applied by the caller).
  final Alignment focusAlignment;

  @override
  Widget build(BuildContext context) {
    final v = video;
    final ready = v != null && v.value.isInitialized;
    final w = width ?? (ready ? v!.value.size.width.round() : null);
    final h = height ?? (ready ? v!.value.size.height.round() : null);
    final contain = reelFitMode(w, h) == ReelFitMode.contain;
    final cover = coverUrl;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (contain && cover != null)
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
            child: Transform.scale(
              scale: 1.1,
              child: Image.network(cover, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
            ),
          ),
        // Cover first, so something shows while the video buffers.
        if (cover != null && !ready)
          Image.network(
            cover,
            fit: contain ? BoxFit.contain : BoxFit.cover,
            alignment: contain ? Alignment.center : focusAlignment,
            errorBuilder: (_, _, _) => const SizedBox(),
          ),
        if (ready)
          FittedBox(
            fit: contain ? BoxFit.contain : BoxFit.cover,
            alignment: contain ? Alignment.center : focusAlignment,
            child: SizedBox(
              width: v!.value.size.width,
              height: v.value.size.height,
              child: VideoPlayer(v),
            ),
          ),
      ],
    );
  }
}
