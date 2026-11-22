import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:tamilya/core/i18n/i18n.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/utils/media_url.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../domain/reel.dart';
import '../reels_providers.dart';
import 'reel_video_surface.dart';

/// What the reel's buttons ask of the list that owns it.
class ReelPageActions {
  const ReelPageActions({
    required this.onLike,
    required this.onSave,
    required this.onComments,
    required this.onShare,
    required this.onMore,
    required this.onAuthor,
    required this.onHashtag,
    required this.onOwnerMenu,
    required this.onFollow,
  });

  /// [onMore] reports; [onOwnerMenu] is the creator's edit / delete menu.
  final VoidCallback onLike, onSave, onComments, onShare, onMore, onAuthor, onOwnerMenu, onFollow;
  final ValueChanged<String> onHashtag;
}

/// One full-screen reel: the video (only the [active] one plays; the next
/// one is [preload]ed), tap to pause, double-tap to like, and the overlay
/// with author, caption, music and the action rail.
class ReelPage extends ConsumerStatefulWidget {
  const ReelPage({
    super.key,
    required this.reel,
    required this.active,
    required this.actions,
    this.preload = false,
    this.bottomInset = 0,
  });

  final Reel reel;
  final bool active, preload;
  final ReelPageActions actions;

  /// Space kept clear at the bottom (e.g. the app's navigation bar).
  final double bottomInset;

  @override
  ConsumerState<ReelPage> createState() => _ReelPageState();
}

class _ReelPageState extends ConsumerState<ReelPage> with WidgetsBindingObserver {
  VideoPlayerController? _video;
  bool _failed = false;
  bool _userPaused = false;
  bool _appVisible = true;
  bool _tickersOn = true;
  bool _captionOpen = false;
  bool _showHeart = false;
  Timer? _heartTimer;

  // Watch-time for the view counter. The tracker is kept here because `ref`
  // can't be used once the widget is being disposed.
  late final ReelViewTracker _tracker = ref.read(reelViewTrackerProvider);
  int _minWatchMs = 3000;
  final _watch = Stopwatch();
  bool _completed = false;
  Duration _lastPosition = Duration.zero;

  bool get _shouldPlay => widget.active && _appVisible && _tickersOn && !_userPaused;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tracker; // read now, while `ref` is usable
    _syncController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Off when the tab is in the background or another page covers this one.
    final on = TickerMode.valuesOf(context).enabled;
    if (on != _tickersOn) {
      _tickersOn = on;
      _applyPlayback();
    }
  }

  @override
  void didUpdateWidget(ReelPage old) {
    super.didUpdateWidget(old);
    if (old.reel.videoUrl != widget.reel.videoUrl) _disposeController();
    if (old.active && !widget.active) {
      _reportView();
      _userPaused = false;
      _captionOpen = false;
    }
    _syncController();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appVisible = state == AppLifecycleState.resumed;
    _applyPlayback();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _heartTimer?.cancel();
    _reportView();
    _disposeController();
    super.dispose();
  }

  /// Keeps a controller only for the active and the preloaded reel.
  void _syncController() {
    final wanted = (widget.active || widget.preload) && widget.reel.videoUrl != null && !_failed;
    if (!wanted) {
      _disposeController();
      return;
    }
    if (_video != null) {
      _applyPlayback();
      return;
    }
    final url = ref.read(mediaResolverProvider)(widget.reel.videoUrl);
    if (url == null) return;
    final video = VideoPlayerController.networkUrl(Uri.parse(url));
    _video = video;
    video.addListener(_onTick);
    video.initialize().then((_) {
      if (!mounted || _video != video) return;
      video.setLooping(true);
      video.setVolume(ref.read(reelMutedProvider) ? 0 : 1);
      setState(() {});
      _applyPlayback();
    }).catchError((Object _) {
      if (mounted && _video == video) setState(() => _failed = true);
    });
  }

  void _disposeController() {
    final video = _video;
    if (video == null) return;
    _video = null;
    video.removeListener(_onTick);
    video.dispose();
    _watch
      ..stop()
      ..reset();
    _completed = false;
    _lastPosition = Duration.zero;
  }

  void _applyPlayback() {
    final video = _video;
    if (video == null || !video.value.isInitialized) return;
    if (_shouldPlay) {
      if (!video.value.isPlaying) video.play();
      _watch.start();
    } else {
      if (video.value.isPlaying) video.pause();
      _watch.stop();
    }
    if (mounted) setState(() {});
  }

  /// Notices the loop wrapping round (= watched to the end).
  void _onTick() {
    final position = _video?.value.position ?? Duration.zero;
    if (position < _lastPosition - const Duration(milliseconds: 500)) _completed = true;
    _lastPosition = position;
  }

  void _reportView() {
    if (!_watch.isRunning && _watch.elapsed == Duration.zero) return;
    _watch.stop();
    _tracker.report(widget.reel, watched: _watch.elapsed, completed: _completed, minWatchMs: _minWatchMs);
    _watch.reset();
  }

  void _togglePause() {
    setState(() => _userPaused = !_userPaused);
    _applyPlayback();
  }

  void _doubleTapLike() {
    if (!widget.reel.isLive) return;
    _heartTimer?.cancel();
    setState(() => _showHeart = true);
    _heartTimer = Timer(const Duration(milliseconds: 750), () {
      if (mounted) setState(() => _showHeart = false);
    });
    if (!widget.reel.isLiked) widget.actions.onLike();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(reelMutedProvider, (_, muted) => _video?.setVolume(muted ? 0 : 1));
    _minWatchMs = ref.watch(reelConfigProvider).value?.viewMinWatchMs ?? 3000;
    final reel = widget.reel;
    final video = _video;
    final ready = video != null && video.value.isInitialized;
    final cover = ref.watch(mediaResolverProvider)(reel.coverUrl);
    // Where to keep framed when the source doesn't match this 9:16 box — the
    // member picked this in the editor; 50/50 is plain center, like before.
    final focusAlignment = Alignment((reel.coverFocusX / 100) * 2 - 1, (reel.coverFocusY / 100) * 2 - 1);

    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ReelVideoSurface(video: video, coverUrl: cover, width: reel.width, height: reel.height, focusAlignment: focusAlignment),
          // On the web the video is an HTML element that would swallow taps and
          // swipes; the interceptor hands them back to Flutter (no-op on phones).
          PointerInterceptor(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _togglePause,
              onDoubleTap: _doubleTapLike,
            ),
          ),
          if (_failed || reel.videoUrl == null)
            _CenterNote(
              icon: Icons.videocam_off_outlined,
              text: reel.videoUrl == null ? reel.status.label : tr("This video can't be played right now."),
            )
          else if (!ready && widget.active)
            const Center(child: CircularProgressIndicator(color: Colors.white70)),
          if (ready && _userPaused)
            const IgnorePointer(
              child: Center(child: Icon(Icons.play_arrow_rounded, size: 84, color: Colors.white70)),
            ),
          if (_showHeart)
            const IgnorePointer(
              child: Center(child: Icon(Icons.favorite, size: 110, color: Color(0xF2FF3B5C))),
            ),
          // Scrim so white text stays readable on bright videos.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x66000000), Colors.transparent, Colors.transparent, Color(0xB3000000)],
                  stops: [0, 0.18, 0.55, 1],
                ),
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 76,
            bottom: widget.bottomInset + 18,
            child: _Details(
              reel: reel,
              captionOpen: _captionOpen,
              onToggleCaption: () => setState(() => _captionOpen = !_captionOpen),
              actions: widget.actions,
            ),
          ),
          Positioned(
            right: 8,
            bottom: widget.bottomInset + 18,
            child: _ActionRail(reel: reel, actions: widget.actions),
          ),
          if (ready)
            Positioned(
              left: 0,
              right: 0,
              bottom: widget.bottomInset,
              child: SizedBox(
                height: 3,
                child: VideoProgressIndicator(
                  video,
                  allowScrubbing: false,
                  padding: EdgeInsets.zero,
                  colors: const VideoProgressColors(
                    playedColor: Colors.white,
                    bufferedColor: Colors.white24,
                    backgroundColor: Colors.white10,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CenterNote extends StatelessWidget {
  const _CenterNote({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white70, size: 44),
              const SizedBox(height: 10),
              Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
            ],
          ),
        ),
      );
}

/// Author, caption, hashtags and music — bottom left.
class _Details extends StatelessWidget {
  const _Details({required this.reel, required this.captionOpen, required this.onToggleCaption, required this.actions});

  final Reel reel;
  final bool captionOpen;
  final VoidCallback onToggleCaption;
  final ReelPageActions actions;

  static const _shadow = [Shadow(color: Colors.black54, blurRadius: 6)];

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white, shadows: _shadow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!reel.isLive) ...[
          _StatusChip(reel: reel),
          const SizedBox(height: 8),
        ],
        Semantics(
          button: true,
          label: tr('Open profile'),
          child: InkWell(
            onTap: actions.onAuthor,
            borderRadius: BorderRadius.circular(20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
                  child: AppAvatar(name: reel.user.name, imagePath: reel.user.avatar, size: 34),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    reel.user.name,
                    overflow: TextOverflow.ellipsis,
                    style: white.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
                if (reel.user.isTrusted) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.verified, color: Colors.lightBlueAccent, size: 16),
                ],
                // Admins can't be followed; hidden entirely once accepted, like Instagram.
                if (!reel.isOwner && !reel.user.isAdmin && reel.user.followStatus != 'ACCEPTED') ...[
                  const SizedBox(width: 10),
                  _FollowChip(status: reel.user.followStatus, onTap: actions.onFollow),
                ],
              ],
            ),
          ),
        ),
        if (reel.caption.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          GestureDetector(
            onTap: onToggleCaption,
            child: Text(
              reel.caption.trim(),
              maxLines: captionOpen ? 12 : 2,
              overflow: TextOverflow.ellipsis,
              style: white.copyWith(fontSize: 14, height: 1.35),
            ),
          ),
        ],
        if (reel.hashtags.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 2,
            children: [
              for (final tag in reel.hashtags.take(6))
                GestureDetector(
                  onTap: () => actions.onHashtag(tag),
                  child: Text('#$tag', style: white.copyWith(fontWeight: FontWeight.w700, fontSize: 13)),
                ),
            ],
          ),
        ],
        if (reel.music != null) ...[
          const SizedBox(height: 8),
          _MusicLine(music: reel.music!),
        ],
      ],
    );
  }
}

class _MusicLine extends StatelessWidget {
  const _MusicLine({required this.music});

  final ReelMusic music;

  @override
  Widget build(BuildContext context) {
    final line = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.music_note, color: Colors.white, size: 16, shadows: _Details._shadow),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            '${music.title} · ${music.artist}',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 13, shadows: _Details._shadow),
          ),
        ),
        if (music.credit != null) ...[
          const SizedBox(width: 4),
          const Icon(Icons.info_outline, color: Colors.white70, size: 14),
        ],
      ],
    );
    if (music.credit == null) return line;
    return GestureDetector(
      // CC BY music must show its credit; it opens on tap.
      onTap: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${music.title} · ${music.artist}', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                SelectableText(music.credit!),
              ],
            ),
          ),
        ),
      ),
      child: line,
    );
  }
}

/// Instagram-style outlined pill next to the creator's name; hidden entirely
/// once followed (handled by the caller, not this widget).
class _FollowChip extends StatelessWidget {
  const _FollowChip({required this.status, required this.onTap});

  /// 'NONE' | 'PENDING'
  final String status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pending = status == 'PENDING';
    return GestureDetector(
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: pending ? 0.5 : 0.85)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Text(
            pending ? tr('Requested') : tr('Follow'),
            style: TextStyle(color: Colors.white.withValues(alpha: pending ? 0.75 : 1), fontSize: 13, fontWeight: FontWeight.w700, shadows: _Details._shadow),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.reel});

  final Reel reel;

  @override
  Widget build(BuildContext context) {
    final color = switch (reel.status) {
      ReelStatus.approved => const Color(0xFF16A34A),
      ReelStatus.pending || ReelStatus.processing => const Color(0xFFFBBF24),
      ReelStatus.draft => Colors.white24,
      _ => const Color(0xFFDC2626),
    };
    final dark = reel.status == ReelStatus.pending || reel.status == ReelStatus.processing;
    final text = reel.status == ReelStatus.approved && !reel.isPublic ? tr('Private') : reel.status.label;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Text(
              text,
              style: TextStyle(color: dark ? Colors.black : Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        if (reel.rejectionReason != null && reel.rejectionReason!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            '${tr('Reason')}: ${reel.rejectionReason!.trim()}',
            style: const TextStyle(color: Colors.white, fontSize: 13, shadows: _Details._shadow),
          ),
        ],
      ],
    );
  }
}

/// Like, comment, save, share, mute and "more" — bottom right.
class _ActionRail extends ConsumerWidget {
  const _ActionRail({required this.reel, required this.actions});

  final Reel reel;
  final ReelPageActions actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = ref.watch(reelMutedProvider);
    final live = reel.isLive;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (live) ...[
          _RailButton(
            icon: reel.isLiked ? Icons.favorite : Icons.favorite_border,
            color: reel.isLiked ? const Color(0xFFFF3B5C) : Colors.white,
            label: compactCount(reel.likes),
            tooltip: reel.isLiked ? tr('Unlike') : tr('Like'),
            onTap: actions.onLike,
          ),
          _RailButton(
            icon: Icons.mode_comment_outlined,
            label: compactCount(reel.comments),
            tooltip: tr('Comments'),
            onTap: actions.onComments,
          ),
          _RailButton(
            icon: reel.isSaved ? Icons.bookmark : Icons.bookmark_border,
            color: reel.isSaved ? const Color(0xFFFBBF24) : Colors.white,
            label: reel.isSaved ? tr('Saved') : tr('Save'),
            tooltip: reel.isSaved ? tr('Remove from saved') : tr('Save'),
            onTap: actions.onSave,
          ),
          _RailButton(icon: Icons.send_outlined, label: compactCount(reel.shares), tooltip: tr('Share'), onTap: actions.onShare),
        ],
        _RailButton(
          icon: muted ? Icons.volume_off_outlined : Icons.volume_up_outlined,
          tooltip: muted ? tr('Unmute') : tr('Mute'),
          onTap: () => ref.read(reelMutedProvider.notifier).toggle(),
        ),
        if (live && !reel.isOwner) _RailButton(icon: Icons.more_horiz, tooltip: tr('More'), onTap: actions.onMore),
        if (reel.isOwner) _RailButton(icon: Icons.more_horiz, tooltip: tr('Manage reel'), onTap: actions.onOwnerMenu),
      ],
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({required this.icon, required this.tooltip, required this.onTap, this.label, this.color = Colors.white});

  final IconData icon;
  final String tooltip;
  final String? label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: tooltip,
            onPressed: onTap,
            iconSize: 30,
            style: IconButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: color),
            icon: Icon(icon, shadows: _Details._shadow),
          ),
          if (label != null)
            Text(
              label!,
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, shadows: _Details._shadow),
            ),
        ],
      ),
    );
  }
}

/// 1234 → 1.2K, 2500000 → 2.5M.
String compactCount(int n) {
  if (n < 1000) return '$n';
  if (n < 1000000) return '${(n / 1000).toStringAsFixed(n < 10000 ? 1 : 0).replaceAll('.0', '')}K';
  return '${(n / 1000000).toStringAsFixed(1).replaceAll('.0', '')}M';
}
