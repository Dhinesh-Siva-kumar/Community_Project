import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../domain/reel.dart';
import '../reels_providers.dart';

/// Instagram-style background-upload indicator. Lives only on the Reels
/// screens (feed/explore/My Reels) — it watches `reelUploadProvider`, which
/// keeps updating after the create screen that started the upload has
/// navigated away, so this shows progress → processing → result no matter
/// which of those three screens the member is on.
class ReelUploadBanner extends ConsumerWidget {
  const ReelUploadBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Auto-dismiss a short while after it lands, like Instagram's toast.
    ref.listen<ReelUploadState?>(reelUploadProvider, (previous, next) {
      if (next?.status == ReelUploadStatus.done) {
        Future.delayed(const Duration(seconds: 4), () {
          if (ref.read(reelUploadProvider)?.status == ReelUploadStatus.done) {
            ref.read(reelUploadProvider.notifier).dismiss();
          }
        });
      }
    });

    final upload = ref.watch(reelUploadProvider);
    if (upload == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final controller = ref.read(reelUploadProvider.notifier);
    final dismissible = upload.status == ReelUploadStatus.done || upload.status == ReelUploadStatus.error;

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            _leading(theme, upload),
            const SizedBox(width: 10),
            Expanded(child: _body(theme, upload)),
            if (upload.status == ReelUploadStatus.error)
              TextButton(onPressed: controller.retry, child: Text(tr('Retry'))),
            if (dismissible)
              IconButton(
                tooltip: tr('Close'),
                icon: const Icon(Icons.close, size: 18),
                onPressed: controller.dismiss,
              ),
          ],
        ),
      ),
    );
  }

  Widget _leading(ThemeData theme, ReelUploadState upload) => switch (upload.status) {
        ReelUploadStatus.uploading => Icon(Icons.cloud_upload_outlined, color: theme.colorScheme.primary),
        ReelUploadStatus.processing =>
          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
        ReelUploadStatus.done => const Icon(Icons.check_circle, color: Color(0xFF16A34A)),
        ReelUploadStatus.error => Icon(Icons.error_outline, color: theme.colorScheme.error),
      };

  Widget _body(ThemeData theme, ReelUploadState upload) {
    final textStyle = theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600);
    return switch (upload.status) {
      ReelUploadStatus.uploading => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('Uploading… {percent}%').replaceAll('{percent}', '${(upload.progress * 100).round()}'), style: textStyle),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: upload.progress > 0 ? upload.progress : null,
              minHeight: 3,
              borderRadius: BorderRadius.circular(2),
            ),
          ],
        ),
      ReelUploadStatus.processing =>
        Text(tr('Processing your video. This usually takes under a minute.'), style: textStyle),
      ReelUploadStatus.done => Text(_doneMessage(upload.reel), style: textStyle),
      ReelUploadStatus.error =>
        Text(upload.error ?? tr("The upload didn't finish. Check your connection and try again."), style: textStyle),
    };
  }

  String _doneMessage(Reel? reel) {
    if (reel == null) return tr('Done.');
    if (reel.status == ReelStatus.processing) return tr("We'll publish it as soon as the video is ready.");
    if (reel.status == ReelStatus.pending) return tr('Sent for review. You will be notified once it is approved.');
    return reel.isPublic ? tr('Your reel is live!') : tr('Published. Only you can see it.');
  }
}
