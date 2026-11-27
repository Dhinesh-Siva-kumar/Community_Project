import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:tamilya/core/i18n/i18n.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/media_url.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/network_image_box.dart';
import '../../data/admin_reels_repository.dart';
import '../../domain/reel.dart';
import '../widgets/reel_page.dart' show compactCount;
import 'admin_reels_screen.dart';
import 'reel_reports_sheet.dart';

/// One reel for an admin: plays it (private and pending reels included, via
/// the signed link the server gives admins), shows its details and offers
/// the moderation actions. Pops `(reel, removed)` after an action.
class AdminReelPreviewScreen extends ConsumerStatefulWidget {
  const AdminReelPreviewScreen({super.key, required this.item});

  final AdminReel item;

  @override
  ConsumerState<AdminReelPreviewScreen> createState() => _AdminReelPreviewScreenState();
}

class _AdminReelPreviewScreenState extends ConsumerState<AdminReelPreviewScreen> {
  late Reel _reel = widget.item.reel;
  VideoPlayerController? _video;
  bool _videoFailed = false;
  bool _busy = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initVideo());
  }

  Future<void> _initVideo() async {
    final url = ref.read(mediaResolverProvider)(_reel.videoUrl);
    if (url == null) {
      setState(() => _videoFailed = true);
      return;
    }
    final c = VideoPlayerController.networkUrl(Uri.parse(url));
    _video = c;
    try {
      await c.initialize();
      await c.setLooping(true);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _videoFailed = true);
    }
  }

  @override
  void dispose() {
    unawaited(_video?.dispose());
    super.dispose();
  }

  Future<void> _run(String action) async {
    if (_busy) return;
    unawaited(_video?.pause());
    final result = await runReelAction(context, ref, _reel, action, onWorking: () => setState(() => _busy = true));
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == null) return;
    if (result.removed) {
      Navigator.of(context).pop(result);
      return;
    }
    setState(() {
      _reel = result.reel;
      _changed = true;
    });
  }

  Future<void> _openReports() async {
    final result = await showReelReportsSheet(context, AdminReel(reel: _reel, pendingReports: widget.item.pendingReports));
    if (result == null || !mounted) return;
    if (result.removed) {
      Navigator.of(context).pop(result);
      return;
    }
    setState(() {
      _reel = result.reel;
      _changed = true;
    });
  }

  void _togglePlay() {
    final v = _video;
    if (v == null || !v.value.isInitialized) return;
    setState(() => v.value.isPlaying ? v.pause() : v.play());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = _reel;
    final actions = reelActionsFor(r);
    final v = _video;
    final ready = v != null && v.value.isInitialized;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed ? (reel: _reel, removed: false) : null);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(tr('Review reel'))),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.55),
                child: AspectRatio(
                  aspectRatio: ready ? v.value.aspectRatio : 9 / 16,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(fit: StackFit.expand, children: [
                      const ColoredBox(color: AppColors.stone900),
                      if (ready)
                        VideoPlayer(v)
                      else if (r.coverUrl != null)
                        NetworkImageBox(path: r.coverUrl, fit: BoxFit.cover, fallbackIcon: Icons.movie_outlined),
                      if (!ready && !_videoFailed) const Center(child: CircularProgressIndicator(color: Colors.white)),
                      if (_videoFailed)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              r.videoUrl == null ? tr('No video yet (still processing or failed).') : tr("Couldn't play this video."),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                      // The <video> view on the web swallows taps; the interceptor lets them through.
                      if (ready)
                        PointerInterceptor(
                          child: Semantics(
                            button: true,
                            label: v.value.isPlaying ? tr('Pause') : tr('Play'),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _togglePlay,
                              child: AnimatedOpacity(
                                opacity: v.value.isPlaying ? 0 : 1,
                                duration: const Duration(milliseconds: 150),
                                child: const Center(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(color: Color(0x73000000), shape: BoxShape.circle),
                                    child: Padding(
                                      padding: EdgeInsets.all(12),
                                      child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 40),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              ReelStatusPill(reel: r),
              Text(r.isPublic ? tr('Public') : tr('Only me'), style: theme.textTheme.labelMedium),
              if (r.isFeatured) Text('★ ${tr('Featured')}', style: theme.textTheme.labelMedium),
              if (widget.item.pendingReports > 0)
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: _openReports,
                  child: Text(
                    widget.item.pendingReports == 1
                        ? tr('1 open report')
                        : tr('{n} open reports').replaceAll('{n}', '${widget.item.pendingReports}'),
                    style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.error, decoration: TextDecoration.underline),
                  ),
                ),
            ]),
            if (r.rejectionReason != null && r.rejectionReason!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('${tr('Reason')}: ${r.rejectionReason!.trim()}', style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: AppAvatar(name: r.user.name, imagePath: r.user.avatar),
              title: Text(r.user.name),
              subtitle: Text('@${r.user.userName}'),
              onTap: () => context.push(AppRoutes.adminUserDetail(r.user.id)),
            ),
            if (r.caption.trim().isNotEmpty) Text(r.caption.trim(), style: theme.textTheme.bodyLarge),
            if (r.hashtags.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(r.hashtags.map((t) => '#$t').join('  '), style: TextStyle(color: theme.colorScheme.primary)),
            ],
            const SizedBox(height: 12),
            for (final (icon, label, value) in <(IconData, String, String?)>[
              (Icons.category_outlined, 'Category', r.category?.name),
              (Icons.place_outlined, 'Location', r.location),
              (Icons.music_note_outlined, 'Music', r.music == null ? null : '${r.music!.title} · ${r.music!.artist}'),
              (Icons.timer_outlined, 'Length', r.durationMs == null ? null : formatReelDuration(r.durationMs!)),
              (Icons.event_outlined, 'Uploaded', r.createdAt == null ? null : adminDate(r.createdAt!)),
              (Icons.publish_outlined, 'Published', r.publishedAt == null ? null : adminDate(r.publishedAt!)),
              (
                Icons.insights_outlined,
                'Engagement',
                '${compactCount(r.views)} ${tr('views')} · ${compactCount(r.likes)} ${tr('likes')} · '
                    '${compactCount(r.comments)} ${tr('comments')} · ${compactCount(r.shares)} ${tr('shares')}',
              ),
            ])
              if (value != null && value.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 10),
                    SizedBox(width: 96, child: Text(tr(label), style: theme.textTheme.labelMedium)),
                    Expanded(child: Text(value)),
                  ]),
                ),
          ]),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: _busy
                ? const SizedBox(height: 48, child: Center(child: CircularProgressIndicator()))
                : Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                    for (final a in actions)
                      a == 'approve' || a == 'unhide'
                          ? FilledButton.icon(onPressed: () => _run(a), icon: Icon(reelActionIcon(a)), label: Text(reelActionLabel(a)))
                          : OutlinedButton.icon(
                              onPressed: () => _run(a),
                              icon: Icon(reelActionIcon(a)),
                              label: Text(reelActionLabel(a)),
                              style: a == 'reject' || a == 'remove'
                                  ? OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error)
                                  : null,
                            ),
                  ]),
          ),
        ),
      ),
    );
  }
}
