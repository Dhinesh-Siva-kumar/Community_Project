import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/utils/media_url.dart';
import '../../../../core/widgets/network_image_box.dart';

/// Post media: a playable video, or images (one full-width image, or a
/// 2-column grid of up to four with a "+N" overlay). Tapping an image opens a
/// full-screen, swipeable, pinch-zoomable viewer.
class PostMedia extends StatelessWidget {
  const PostMedia({super.key, required this.images, this.video});

  final List<String> images;
  final String? video;

  static const _radius = BorderRadius.all(Radius.circular(12));

  void _open(BuildContext context, int index) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => ImageViewerScreen(images: images, initialIndex: index),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (video != null && video!.isNotEmpty) return _PostVideo(path: video!);
    if (images.isEmpty) return const SizedBox.shrink();

    if (images.length == 1) {
      return GestureDetector(
        onTap: () => _open(context, 0),
        child: AspectRatio(
          aspectRatio: 16 / 10,
          child: NetworkImageBox(path: images.first, borderRadius: _radius),
        ),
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
          GestureDetector(
            onTap: () => _open(context, i),
            child: Stack(
              fit: StackFit.expand,
              children: [
                NetworkImageBox(path: shown[i], borderRadius: _radius),
                if (i == shown.length - 1 && extra > 0)
                  DecoratedBox(
                    decoration: const BoxDecoration(color: Colors.black45, borderRadius: _radius),
                    child: Center(
                      child: Text(
                        tr('+$extra'),
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Full-screen image gallery.
class ImageViewerScreen extends ConsumerStatefulWidget {
  const ImageViewerScreen({super.key, required this.images, this.initialIndex = 0});

  final List<String> images;
  final int initialIndex;

  @override
  ConsumerState<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends ConsumerState<ImageViewerScreen> {
  late final _controller = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resolve = ref.watch(mediaResolverProvider);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: widget.images.length > 1 ? Text('${_index + 1} / ${widget.images.length}') : null,
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.images.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) {
          final url = resolve(widget.images[i]);
          return InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(
              child: url == null
                  ? const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48)
                  : Image.network(
                      url,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
                      loadingBuilder: (_, child, progress) =>
                          progress == null ? child : const Center(child: CircularProgressIndicator()),
                    ),
            ),
          );
        },
      ),
    );
  }
}

/// Inline video: a play tile until tapped, then the player loads and plays
/// in place with tap-to-pause and a progress bar.
class _PostVideo extends ConsumerStatefulWidget {
  const _PostVideo({required this.path});

  final String path;

  @override
  ConsumerState<_PostVideo> createState() => _PostVideoState();
}

class _PostVideoState extends ConsumerState<_PostVideo> {
  VideoPlayerController? _video;
  bool _loading = false;
  bool _failed = false;

  void _start() {
    final url = ref.read(mediaResolverProvider)(widget.path);
    if (url == null) {
      setState(() => _failed = true);
      return;
    }
    final video = VideoPlayerController.networkUrl(Uri.parse(url));
    setState(() {
      _video = video;
      _loading = true;
      _failed = false;
    });
    video.initialize().then((_) {
      if (!mounted) return;
      setState(() => _loading = false);
      video.play();
    }).catchError((Object _) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final video = _video;
    final ready = video != null && video.value.isInitialized;

    return ClipRRect(
      borderRadius: PostMedia._radius,
      child: ColoredBox(
        color: Colors.black,
        child: AspectRatio(
          aspectRatio: ready ? video.value.aspectRatio.clamp(0.5, 2.0) : 16 / 9,
          child: ready
              ? GestureDetector(
                  onTap: () => setState(() => video.value.isPlaying ? video.pause() : video.play()),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      VideoPlayer(video),
                      ValueListenableBuilder<VideoPlayerValue>(
                        valueListenable: video,
                        builder: (_, v, _) => v.isPlaying
                            ? const SizedBox.shrink()
                            : const Icon(Icons.play_circle_fill, size: 56, color: Colors.white70),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: VideoProgressIndicator(
                          video,
                          allowScrubbing: true,
                          colors: VideoProgressColors(playedColor: scheme.primary),
                        ),
                      ),
                    ],
                  ),
                )
              : InkWell(
                  onTap: _loading ? null : _start,
                  child: Center(
                    child: _loading
                        ? const CircularProgressIndicator()
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.play_circle_fill, size: 56, color: Colors.white),
                              if (_failed) ...[
                                const SizedBox(height: 6),
                                Text(tr("Couldn't play this video. Tap to retry."),
                                    style: const TextStyle(color: Colors.white70)),
                              ],
                            ],
                          ),
                  ),
                ),
        ),
      ),
    );
  }
}
