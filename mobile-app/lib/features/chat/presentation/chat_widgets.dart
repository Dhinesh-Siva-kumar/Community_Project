import 'dart:convert' show base64Decode;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';
import 'package:video_player/video_player.dart';

import '../../../core/utils/launcher.dart';
import '../../../core/utils/media_url.dart';
import '../../../core/widgets/network_image_box.dart';
import '../data/chat_repository.dart';

// Widgets shared by the one-to-one thread and the community group chat.

class DayChip extends StatelessWidget {
  const DayChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    );
  }
}

class PhotoAttachment extends StatelessWidget {
  const PhotoAttachment({super.key, required this.attachment});

  final ChatAttachment attachment;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    image: true,
    label: tr('Photo. Tap to open.'),
    child: GestureDetector(
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => ChatPhotoViewer(path: attachment.url))),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 280, minWidth: 160, maxWidth: 240),
        // No radius of its own: the bubble is edge to edge around the photo and
        // already clips to its own corner radius (Clip.antiAlias), so rounding
        // here too would leave slivers of bubble colour in the corners.
        child: NetworkImageBox(path: attachment.url, width: 240, fit: BoxFit.cover),
      ),
    ),
  );
}

final _chatThumbCache = <String, Uint8List>{};

/// Decodes a `data:image/...;base64,` preview once and keeps it, since bubbles rebuild often.
Uint8List? chatThumbBytes(String? dataUri) {
  if (dataUri == null) return null;
  final comma = dataUri.indexOf(',');
  if (comma < 0) return null;
  try {
    return _chatThumbCache.putIfAbsent(dataUri, () => base64Decode(dataUri.substring(comma + 1)));
  } on FormatException {
    return null;
  }
}


/// A video in a chat: a poster tile that opens the player.
class VideoAttachment extends ConsumerWidget {
  const VideoAttachment({super.key, required this.attachment, required this.messageId, this.refreshUrl});

  final ChatAttachment attachment;
  final String messageId;

  /// Fetches a fresh link for [messageId]; defaults to the one-to-one chat endpoint.
  final Future<String> Function(String messageId)? refreshUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    button: true,
    label: tr('Video. Tap to play.'),
    child: GestureDetector(
      onTap: () async {
        // The link in the message expires after a few hours: ask for a fresh one each time it is opened.
        final path = await (refreshUrl ?? ref.read(chatRepositoryProvider).attachmentUrl)(messageId).catchError((Object _) => attachment.url);
        if (!context.mounted) return;
        await Navigator.of(context)
            .push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => ChatVideoScreen(path: path)));
      },
      child: Container(
        width: 220,
        height: 140,
        color: Colors.black,
        child: Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            if (chatThumbBytes(attachment.thumbnail) case final bytes?)
              Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox.shrink()),
            const Center(child: Icon(Icons.play_circle_fill_rounded, size: 52, color: Colors.white70)),
            Positioned(
              left: 8,
              right: 8,
              bottom: 6,
              child: Text(
                [attachment.name ?? tr('Video'), formatFileSize(attachment.size)].where((s) => s.isNotEmpty).join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A document in a chat: icon, name and size; tap opens it in another app.
class FileAttachment extends ConsumerWidget {
  const FileAttachment({super.key, required this.attachment, required this.messageId, required this.color, this.refreshUrl});

  final ChatAttachment attachment;
  final String messageId;

  /// Fetches a fresh link for [messageId]; defaults to the one-to-one chat endpoint.
  final Future<String> Function(String messageId)? refreshUrl;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = attachment.name ?? tr('Document');
    return Semantics(
      button: true,
      label: '${tr('Document')}: $name',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () async {
          final path = await (refreshUrl ?? ref.read(chatRepositoryProvider).attachmentUrl)(messageId).catchError((Object _) => attachment.url);
          final url = ref.read(mediaResolverProvider)(path);
          if (url != null && context.mounted) await openExternal(context, Uri.parse(url));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.insert_drive_file_outlined, size: 32, color: color),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                    if (formatFileSize(attachment.size).isNotEmpty)
                      Text(formatFileSize(attachment.size), style: TextStyle(color: color.withValues(alpha: 0.7), fontSize: 11)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.download_rounded, size: 20, color: color.withValues(alpha: 0.7)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen video player for a chat video (plays/pauses on tap).
class ChatVideoScreen extends ConsumerStatefulWidget {
  const ChatVideoScreen({super.key, required this.path});

  final String path;

  @override
  ConsumerState<ChatVideoScreen> createState() => _ChatVideoScreenState();
}

class _ChatVideoScreenState extends ConsumerState<ChatVideoScreen> {
  VideoPlayerController? _video;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final url = ref.read(mediaResolverProvider)(widget.path);
    if (url == null) {
      _failed = true;
      return;
    }
    final video = VideoPlayerController.networkUrl(Uri.parse(url));
    _video = video;
    video.initialize().then((_) {
      if (!mounted) return;
      setState(() {});
      video.play();
    }).catchError((Object _) {
      if (mounted) setState(() => _failed = true);
    });
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    final ready = video != null && video.value.isInitialized;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: Center(
        child: _failed
            ? Text(tr("Couldn't play this video."), style: const TextStyle(color: Colors.white))
            : !ready
                ? const CircularProgressIndicator()
                : GestureDetector(
                    onTap: () => setState(() => video.value.isPlaying ? video.pause() : video.play()),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        AspectRatio(aspectRatio: video.value.aspectRatio, child: VideoPlayer(video)),
                        if (!video.value.isPlaying) const Icon(Icons.play_circle_fill_rounded, size: 64, color: Colors.white70),
                      ],
                    ),
                  ),
      ),
      bottomNavigationBar: ready ? VideoProgressIndicator(video, allowScrubbing: true) : null,
    );
  }
}

/// Confirms a picked video/document with an optional caption; pops the caption to send.
class FilePreviewDialog extends StatefulWidget {
  const FilePreviewDialog({super.key, required this.kind, required this.name, required this.size, required this.initialCaption});

  final String kind, name, initialCaption;
  final int size;

  @override
  State<FilePreviewDialog> createState() => FilePreviewDialogState();
}

class FilePreviewDialogState extends State<FilePreviewDialog> {
  late final _caption = TextEditingController(text: widget.initialCaption);

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.kind == 'video' ? tr('Send video') : tr('Send document')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(widget.kind == 'video' ? Icons.videocam_outlined : Icons.insert_drive_file_outlined, size: 32),
          title: Text(widget.name, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(formatFileSize(widget.size)),
        ),
        TextField(
          controller: _caption,
          maxLength: 2000,
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: tr('Add a caption (optional)'), counterText: ''),
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Cancel'))),
      FilledButton.icon(
        onPressed: () => Navigator.of(context).pop(_caption.text.trim()),
        icon: const Icon(Icons.send_rounded, size: 18),
        label: Text(tr('Send')),
      ),
    ],
  );
}

/// Full-screen photo with pinch to zoom.
class ChatPhotoViewer extends StatelessWidget {
  const ChatPhotoViewer({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
    body: InteractiveViewer(
      maxScale: 5,
      child: Center(
        child: NetworkImageBox(path: path, fit: BoxFit.contain),
      ),
    ),
  );
}

/// Shows the picked photo with an optional caption; pops the caption to send.
class PhotoPreviewDialog extends StatefulWidget {
  const PhotoPreviewDialog({super.key, required this.bytes, required this.initialCaption});

  final Uint8List bytes;
  final String initialCaption;

  @override
  State<PhotoPreviewDialog> createState() => PhotoPreviewDialogState();
}

class PhotoPreviewDialogState extends State<PhotoPreviewDialog> {
  late final _caption = TextEditingController(text: widget.initialCaption);

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('Send photo')),
    contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: Image.memory(widget.bytes, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _caption,
            maxLength: 2000,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: tr('Add a caption (optional)'), counterText: ''),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Cancel'))),
      FilledButton.icon(
        onPressed: () => Navigator.of(context).pop(_caption.text.trim()),
        icon: const Icon(Icons.send_rounded, size: 18),
        label: Text(tr('Send')),
      ),
    ],
  );
}
