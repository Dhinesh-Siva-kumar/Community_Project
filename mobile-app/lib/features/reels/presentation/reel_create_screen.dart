import 'dart:async';
import 'dart:io' show File;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:tamilya/core/i18n/i18n.dart';
import 'package:video_player/video_player.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/utils/media_url.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../data/reels_repository.dart';
import '../domain/reel.dart';
import '../domain/reel_fit.dart';
import 'reels_providers.dart';
import 'widgets/reel_details_form.dart';
import 'widgets/reel_video_surface.dart';

enum _Step { pick, edit, details }

/// What the editor did, returned to the page that pushed it.
enum ReelEditorResult { saved, deleted }

enum _EditTab { trim, music, cover }

/// Create a reel (`/reels/create`) or finish one (`/reels/:id/edit`):
///
///   pick or record → edit (trim · music · cover) → details (caption · tags
///   · visibility · rights) → publish
///
/// There is no draft resting state for a new upload, and — Instagram-style —
/// this screen doesn't stick around to show the result either: "Publish"
/// hands the file and every collected field to `reelUploadProvider`'s
/// controller (`reels_providers.dart`), which keeps running (and
/// auto-publishes the reel once ffmpeg finishes) independently of this
/// screen, and immediately `context.go`s to [basePath] (the main feed, or
/// the admin console's own copy of it), where `ReelUploadBanner` shows the
/// live progress/result.
///
/// Finishing an existing reel (`/reels/:id/edit` — a legacy draft, or a
/// rejected one being resubmitted) skips straight to `details`, which
/// already has its reel, and keeps the old Save-draft / Publish form
/// ([ReelDetailsForm]) and inline status — it never redirects.
///
/// Cutting, mixing and transcoding happen on the server, like on the web.
class ReelCreateScreen extends ConsumerStatefulWidget {
  const ReelCreateScreen({super.key, this.editReelId, this.basePath = AppRoutes.reels});

  /// An existing reel of the member's (draft, failed, rejected…): opens on
  /// the details step.
  final String? editReelId;

  /// Where a successful new upload lands — `/reels` normally, or
  /// `/admin/reels/watch` when the admin console reuses this screen.
  final String basePath;

  @override
  ConsumerState<ReelCreateScreen> createState() => _ReelCreateScreenState();
}

class _ReelCreateScreenState extends ConsumerState<ReelCreateScreen> {
  _Step _step = _Step.pick;
  _EditTab _tab = _EditTab.trim;

  // Source + preview
  ReelSource? _source;
  XFile? _picked;
  VideoPlayerController? _video;
  Duration _duration = Duration.zero;
  bool _loadingVideo = false;

  // Edit decisions
  Duration _trimStart = Duration.zero;
  Duration _trimEnd = Duration.zero;
  Duration _cover = Duration.zero;
  // Percentage (0-100) of the frame kept centered where BoxFit.cover crops it.
  double _coverFocusX = 50;
  double _coverFocusY = 50;
  ReelTrack? _track;
  Duration _trackStart = Duration.zero;
  double _originalVolume = 100;
  double _musicVolume = 70;
  VideoPlayerController? _music;

  // Details — collected here instead of a later "finish" step (new reels only).
  final _captionCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _tagCtrl = TextEditingController();
  List<String> _tags = [];
  int? _categoryId;
  bool _public = true;
  bool _rights = false;
  bool _triedPublish = false;
  String? _tagError;

  // Server copy
  Reel? _reel;
  Timer? _poll;
  bool _loadingReel = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    if (widget.editReelId != null) _loadExisting(widget.editReelId!);
  }

  @override
  void dispose() {
    _poll?.cancel();
    _video?.removeListener(_onVideoTick);
    _video?.dispose();
    _music?.dispose();
    _captionCtrl.dispose();
    _locationCtrl.dispose();
    _tagCtrl.dispose();
    super.dispose();
  }

  /// Turns the typed text into chips (space, comma or Enter ends a tag).
  void _commitTag() {
    final parts = _tagCtrl.text.split(RegExp(r'[\s,]+')).map((t) => t.replaceFirst(RegExp(r'^#+'), '')).where((t) => t.isNotEmpty);
    String? error;
    final next = [..._tags];
    for (final t in parts) {
      if (!reelHashtagPattern.hasMatch(t)) {
        error = tr('Hashtags can only have letters, numbers and _.');
        continue;
      }
      if (next.length >= _config.maxHashtags) {
        error = tr('Up to {n} hashtags.').replaceAll('{n}', '${_config.maxHashtags}');
        break;
      }
      if (!next.any((x) => x.toLowerCase() == t.toLowerCase())) next.add(t);
    }
    setState(() {
      _tags = next;
      _tagError = error;
      if (error == null) _tagCtrl.clear();
    });
  }

  ReelConfig get _config => ref.read(reelConfigProvider).value ?? const ReelConfig();
  Duration get _maxLength => Duration(seconds: _config.maxDurationSec);
  Duration get _length => _trimEnd - _trimStart;

  // ── Existing reel ───────────────────────────────────────────────────────

  Future<void> _loadExisting(String id) async {
    setState(() {
      _loadingReel = true;
      _loadError = null;
      _step = _Step.details;
    });
    try {
      final reel = await ref.read(reelsRepositoryProvider).reel(id);
      if (!mounted) return;
      setState(() {
        _reel = reel;
        _loadingReel = false;
      });
      if (reel.status == ReelStatus.processing) _startPolling();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loadingReel = false;
          _loadError = e.message;
        });
      }
    }
  }

  // ── Pick ────────────────────────────────────────────────────────────────

  Future<void> _pick(ImageSource from) async {
    final XFile? file;
    try {
      file = await ImagePicker().pickVideo(source: from, maxDuration: const Duration(minutes: 10));
    } on Exception {
      if (mounted) context.showSnack(tr("Couldn't open the camera or gallery."), error: true);
      return;
    }
    if (file == null || !mounted) return;

    final size = await file.length();
    final name = file.name.contains('.') ? file.name : '${file.name}.mp4';
    final source = ReelSource(
      name: name,
      size: size,
      path: kIsWeb ? null : file.path,
      bytes: kIsWeb ? await file.readAsBytes() : null,
    );
    if (!mounted) return;
    if (!source.isAccepted && !(file.mimeType?.startsWith('video/') ?? false)) {
      context.showSnack(tr('Choose an MP4, MOV or WebM video.'), error: true);
      return;
    }
    if (size > _config.maxUploadBytes) {
      context.showSnack(
        tr('This video is too large (max {mb} MB).').replaceAll('{mb}', '${_config.maxUploadBytes ~/ (1024 * 1024)}'),
        error: true,
      );
      return;
    }
    await _openPreview(file, source);
  }

  Future<void> _openPreview(XFile file, ReelSource source) async {
    setState(() => _loadingVideo = true);
    await _video?.dispose();
    final video = kIsWeb
        ? VideoPlayerController.networkUrl(Uri.parse(file.path))
        : VideoPlayerController.file(File(file.path));
    try {
      await video.initialize();
    } on Exception {
      await video.dispose();
      if (mounted) {
        setState(() => _loadingVideo = false);
        context.showSnack(tr("This video can't be opened. Try another one."), error: true);
      }
      return;
    }
    if (!mounted) {
      await video.dispose();
      return;
    }
    final duration = video.value.duration;
    if (duration < const Duration(seconds: 1)) {
      await video.dispose();
      setState(() => _loadingVideo = false);
      if (mounted) context.showSnack(tr('This video is too short.'), error: true);
      return;
    }
    unawaited(video.setLooping(false));
    video.addListener(_onVideoTick);
    setState(() {
      _picked = file;
      _source = source;
      _video = video;
      _duration = duration;
      _trimStart = Duration.zero;
      _trimEnd = duration > _maxLength ? _maxLength : duration;
      _cover = Duration.zero;
      _coverFocusX = 50;
      _coverFocusY = 50;
      _loadingVideo = false;
      _tab = _EditTab.trim;
      _step = _Step.edit;
    });
    _applyVolumes();
    unawaited(video.play());
  }

  /// Keeps the preview inside the trimmed range and the music in step.
  void _onVideoTick() {
    final video = _video;
    if (video == null || !video.value.isInitialized) return;
    final pos = video.value.position;
    if (video.value.isPlaying && (pos >= _trimEnd || pos < _trimStart - const Duration(milliseconds: 300))) {
      video.seekTo(_trimStart);
      _syncMusic(restart: true);
      return;
    }
    _syncMusic();
    if (mounted) setState(() {});
  }

  void _syncMusic({bool restart = false}) {
    final music = _music;
    final video = _video;
    if (music == null || video == null || !music.value.isInitialized) return;
    if (!video.value.isPlaying) {
      if (music.value.isPlaying) music.pause();
      return;
    }
    final expected = _trackStart + (video.value.position - _trimStart);
    final drift = (music.value.position - expected).inMilliseconds.abs();
    if (restart || drift > 350) music.seekTo(expected);
    if (!music.value.isPlaying) music.play();
  }

  void _pausePreview() {
    unawaited(_video?.pause());
    unawaited(_music?.pause());
  }

  void _applyVolumes() {
    _video?.setVolume(_originalVolume / 100);
    _music?.setVolume(_musicVolume / 100);
  }

  Future<void> _selectTrack(ReelTrack? track) async {
    await _music?.dispose();
    _music = null;
    setState(() {
      _track = track;
      _trackStart = Duration.zero;
    });
    if (track == null) return;
    final url = ref.read(mediaResolverProvider)(track.url);
    if (url == null) return;
    final music = VideoPlayerController.networkUrl(Uri.parse(url));
    _music = music;
    try {
      await music.initialize();
      await music.setLooping(true);
      _applyVolumes();
      _syncMusic(restart: true);
    } on Exception {
      if (mounted && _music == music) {
        context.showSnack(tr("Couldn't play this track."), error: true);
      }
    }
  }

  void _setTrim(RangeValues v) {
    var start = Duration(milliseconds: v.start.round());
    var end = Duration(milliseconds: v.end.round());
    // Keep the clip between 1 s and the server's maximum.
    if (end - start > _maxLength) {
      if (start != _trimStart) {
        end = start + _maxLength;
      } else {
        start = end - _maxLength;
      }
    }
    if (end - start < const Duration(seconds: 1)) return;
    final startMoved = start != _trimStart;
    setState(() {
      _trimStart = start;
      _trimEnd = end;
      if (_cover < start || _cover > end) _cover = start;
    });
    _video?.seekTo(startMoved ? start : end - const Duration(milliseconds: 600));
  }

  void _setCover(double ms) {
    final at = Duration(milliseconds: ms.round());
    setState(() => _cover = at);
    _video
      ?..pause()
      ..seekTo(at);
    _music?.pause();
  }

  void _togglePreview() {
    final video = _video;
    if (video == null) return;
    if (video.value.isPlaying) {
      video.pause();
      _music?.pause();
    } else {
      if (video.value.position < _trimStart || video.value.position >= _trimEnd) video.seekTo(_trimStart);
      video.play();
      _syncMusic(restart: true);
    }
    setState(() {});
  }

  /// Whether the preview fills the player edge-to-edge (cover) or shows the
  /// whole frame over a blurred backdrop (contain) — see domain/reel_fit.dart.
  ReelFitMode get _fitMode {
    final size = _video?.value.size;
    if (size == null || size.height == 0) return ReelFitMode.cover;
    return reelFitMode(size.width.round(), size.height.round());
  }

  /// Which axis the 9:16 preview box crops: BoxFit.cover only ever has slack
  /// along ONE axis (the other is scaled to fit exactly), so there is
  /// nothing to reposition when the source is already close to 9:16 — or,
  /// now, when the preview shows the whole frame (contain) instead of cropping.
  String? get _cropAxis {
    final size = _video?.value.size;
    if (size == null || size.height == 0 || _fitMode == ReelFitMode.contain) return null;
    final diff = size.width / size.height - 9 / 16;
    if (diff.abs() < 0.02) return null;
    return diff > 0 ? 'x' : 'y';
  }

  /// `FittedBox.alignment` for the current focus point (-1..1 on each axis).
  Alignment get _focusAlignment => Alignment((_coverFocusX / 100) * 2 - 1, (_coverFocusY / 100) * 2 - 1);

  // ── Upload (editing() flow only — a new upload backgrounds itself via
  // reelUploadProvider and this screen never sees it again) ─────────────────

  /// Validates the details collected in this step and, if they check out,
  /// hands the file and details to `reelUploadProvider` to upload and
  /// auto-publish in the background, then leaves for the Reels feed right
  /// away — the banner there picks up the progress/result from here on.
  void _validateAndUpload() {
    _commitTag();
    setState(() => _triedPublish = true);
    if (_tagError != null || !_rights || (_public && _categoryId == null)) return;
    final source = _source;
    if (source == null) return;
    _pausePreview();
    final edit = ReelEdit(
      trimStartMs: _trimStart.inMilliseconds,
      trimEndMs: _trimEnd.inMilliseconds,
      coverTimeMs: _cover.inMilliseconds,
      coverFocusX: _coverFocusX.round(),
      coverFocusY: _coverFocusY.round(),
      muted: _originalVolume == 0,
      originalVolume: _originalVolume.round(),
      trackId: _track?.id,
      trackStartMs: _trackStart.inMilliseconds,
      musicVolume: _musicVolume.round(),
    );
    final details = ReelDetails(
      caption: _captionCtrl.text,
      hashtags: _tags,
      categoryId: _categoryId,
      location: _locationCtrl.text,
      isPublic: _public,
    );
    unawaited(ref.read(reelUploadProvider.notifier).start(source, edit, details));
    context.go(widget.basePath);
  }

  /// Checks every 3 s until the server has finished (or given up on) the video.
  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) async {
      final id = _reel?.id;
      if (id == null) return;
      try {
        final reel = await ref.read(reelsRepositoryProvider).reel(id);
        if (!mounted) return;
        setState(() => _reel = reel);
        if (reel.status != ReelStatus.processing) _poll?.cancel();
      } on ApiException {
        // A dropped poll is retried on the next tick.
      }
    });
  }

  Future<void> _retry() async {
    final reel = _reel;
    if (reel == null) return;
    try {
      final updated = await ref.read(reelsRepositoryProvider).retry(reel.id);
      if (!mounted) return;
      setState(() => _reel = updated);
      _startPolling();
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  // ── Details ─────────────────────────────────────────────────────────────

  Future<void> _submit(ReelDetails details, {required bool publish}) async {
    final reel = _reel;
    if (reel == null) return;
    final repo = ref.read(reelsRepositoryProvider);
    try {
      await repo.updateDetails(reel.id, details);
      final result = publish ? await repo.publish(reel.id) : null;
      if (!mounted) return;
      final message = switch (result?.status) {
        null => tr('Draft saved.'),
        ReelStatus.processing => tr("We'll publish it as soon as the video is ready."),
        ReelStatus.pending => tr('Sent for review. You will be notified once it is approved.'),
        _ => result!.isPublic ? tr('Your reel is live!') : tr('Published. Only you can see it.'),
      };
      context.showSnack(message);
      ref.invalidate(myReelsProvider(MyReelsList.mine));
      _poll?.cancel();
      // Back to where the member started (Reels tab, My reels or the player);
      // opened from a link with nothing underneath, go to My reels.
      context.canPop() ? context.pop(ReelEditorResult.saved) : context.go(AppRoutes.myReels);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _discard() async {
    final reel = _reel;
    final ok = await confirmAction(
      context,
      title: reel == null ? tr('Discard this video?') : tr('Delete this reel?'),
      message: reel == null ? tr('Your edits will be lost.') : tr('It will be removed from your reels. This cannot be undone.'),
      confirmLabel: reel == null ? tr('Discard') : tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    if (reel != null) {
      try {
        await ref.read(reelsRepositoryProvider).delete(reel.id);
        ref.invalidate(myReelsProvider(MyReelsList.mine));
      } on ApiException catch (e) {
        if (mounted) context.showSnack(e.message, error: true);
        return;
      }
    }
    if (!mounted) return;
    // Tell the page underneath (e.g. the player) so it drops the reel.
    final result = reel == null ? null : ReelEditorResult.deleted;
    context.canPop() ? context.pop(result) : context.go(AppRoutes.myReels);
  }

  Future<bool> _confirmLeave() async {
    if (_step == _Step.pick || _step == _Step.details) return true;
    return confirmAction(
      context,
      title: tr('Discard this video?'),
      message: tr('Your edits will be lost.'),
      confirmLabel: tr('Discard'),
      destructive: true,
    );
  }

  // ── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(reelConfigProvider);
    final title = switch (_step) {
      _Step.pick => tr('New reel'),
      _Step.edit => tr('Edit video'),
      _Step.details => widget.editReelId == null ? tr('Details') : tr('Edit reel'),
    };
    return PopScope(
      canPop: _step == _Step.pick || _step == _Step.details,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) context.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: [
            if (_step == _Step.details && _reel != null)
              IconButton(tooltip: tr('Delete'), icon: const Icon(Icons.delete_outline), onPressed: _discard),
          ],
        ),
        body: config.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => _Note(icon: Icons.wifi_off_rounded, text: e is ApiException ? e.message : tr("Couldn't load reels.")),
          data: (c) {
            if (!c.enabled) return _Note(icon: Icons.movie_filter_outlined, text: tr("Reels aren't available yet."));
            return switch (_step) {
              _Step.pick => c.uploadsEnabled
                  ? _PickStep(loading: _loadingVideo, config: c, onPick: _pick)
                  : _Note(icon: Icons.cloud_off_outlined, text: tr("Uploading reels isn't available right now.")),
              _Step.edit => _editStep(c),
              _Step.details => _detailsStep(c),
            };
          },
        ),
      ),
    );
  }

  Widget _detailsStep(ReelConfig c) {
    if (_loadingReel) return const Center(child: CircularProgressIndicator());
    if (_loadError != null) {
      return _Note(icon: Icons.error_outline, text: _loadError!, onRetry: () => _loadExisting(widget.editReelId!));
    }
    // A new reel never lingers here past the tap — Publish hands off to
    // reelUploadProvider and leaves immediately — so this is always the form.
    if (widget.editReelId == null) return _newReelDetailsStep(Theme.of(context));
    final reel = _reel;
    if (reel == null) return const SizedBox.shrink();
    return ReelDetailsForm(reel: reel, config: c, onRetryProcessing: _retry, onSubmit: _submit);
  }

  /// Caption, hashtags, category, location, visibility and the rights check
  /// for a brand-new upload — collected before the file is sent, since
  /// "Publish" here is what starts the upload (there is no later finish step).
  Widget _newReelDetailsStep(ThemeData theme) {
    final video = _video;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        if (video != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            // A fixed 9:16 box the video fits into — cropped edge-to-edge
            // when close enough to 9:16, or shown whole over a blurred
            // backdrop otherwise, matching the published reel everywhere else.
            child: AspectRatio(
              aspectRatio: 9 / 16,
              child: ColoredBox(
                color: Colors.black,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: ReelVideoSurface(video: video, focusAlignment: _focusAlignment),
                    ),
                    Positioned.fill(
                      child: PointerInterceptor(
                        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _togglePreview),
                      ),
                    ),
                    if (!video.value.isPlaying)
                      const IgnorePointer(child: Icon(Icons.play_arrow_rounded, size: 56, color: Colors.white70)),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        ..._detailsFields(theme),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: _validateAndUpload, icon: const Icon(Icons.send_outlined), label: Text(tr('Publish'))),
      ],
    );
  }

  /// Leaves the editor for the details step; nothing is sent to the server yet.
  void _toDetails() {
    _pausePreview();
    setState(() => _step = _Step.details);
  }

  Widget _editStep(ReelConfig c) {
    final video = _video;
    if (video == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: ColoredBox(
            color: Colors.black,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Cropped edge-to-edge when close enough to 9:16, or shown
                // whole over a blurred backdrop otherwise — matches how the
                // published reel is displayed everywhere else.
                Positioned.fill(
                  child: ReelVideoSurface(video: video, focusAlignment: _focusAlignment),
                ),
                Positioned.fill(
                  // Web: the <video> element would swallow taps (no-op on phones).
                  child: PointerInterceptor(
                    child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _togglePreview),
                  ),
                ),
                if (!video.value.isPlaying)
                  const IgnorePointer(child: Icon(Icons.play_arrow_rounded, size: 72, color: Colors.white70)),
                Positioned(
                  left: 12,
                  bottom: 10,
                  child: _Pill(text: '${clock(video.value.position - _trimStart)} / ${clock(_length)}'),
                ),
              ],
            ),
          ),
        ),
        Material(
          color: theme.colorScheme.surface,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<_EditTab>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: _EditTab.trim, icon: const Icon(Icons.content_cut), label: Text(tr('Trim'))),
                      ButtonSegment(value: _EditTab.music, icon: const Icon(Icons.music_note), label: Text(tr('Music'))),
                      ButtonSegment(value: _EditTab.cover, icon: const Icon(Icons.image_outlined), label: Text(tr('Cover'))),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) {
                      setState(() => _tab = s.first);
                      if (s.first == _EditTab.cover) _setCover(_cover.inMilliseconds.toDouble());
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 190,
                    child: switch (_tab) {
                      _EditTab.trim => _trimPanel(theme),
                      _EditTab.music => _musicPanel(theme),
                      _EditTab.cover => _coverPanel(theme),
                    },
                  ),
                  FilledButton.icon(
                    onPressed: _toDetails,
                    icon: const Icon(Icons.arrow_forward),
                    label: Text(tr('Next')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Caption, hashtags, category, location, visibility and the rights check
  /// — collected here, before the file is uploaded, instead of in a later
  /// "finish" step.
  List<Widget> _detailsFields(ThemeData theme) {
    final categories = ref.watch(reelCategoriesProvider);
    return [
      TextField(
        controller: _captionCtrl,
        maxLength: _config.captionMaxLength,
        minLines: 2,
        maxLines: 6,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: tr('Caption'), hintText: tr('What is this reel about?'), alignLabelWithHint: true),
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _tagCtrl,
        decoration: InputDecoration(
          labelText: tr('Hashtags'),
          hintText: tr('e.g. pongal food'),
          prefixText: '#',
          errorText: _tagError,
          helperText: tr('Press space or Enter after each one.'),
          suffixIcon: IconButton(tooltip: tr('Add'), icon: const Icon(Icons.add), onPressed: _commitTag),
        ),
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _commitTag(),
        onChanged: (v) {
          if (v.endsWith(' ') || v.endsWith(',')) _commitTag();
        },
      ),
      if (_tags.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in _tags)
              InputChip(
                label: Text('#$t'),
                onDeleted: () => setState(() => _tags = [for (final x in _tags) if (x != t) x]),
                deleteButtonTooltipMessage: tr('Remove'),
              ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      categories.when(
        loading: () => const LinearProgressIndicator(),
        error: (_, _) => const SizedBox.shrink(),
        data: (list) => DropdownButtonFormField<int?>(
          initialValue: list.any((cat) => cat.id == _categoryId) ? _categoryId : null,
          decoration: InputDecoration(
            labelText: _public ? tr('Category *') : tr('Category'),
            errorText: _triedPublish && _public && _categoryId == null ? tr('A category is required for public reels.') : null,
          ),
          items: [
            if (!_public) DropdownMenuItem<int?>(value: null, child: Text(tr('No category'))),
            for (final cat in list) DropdownMenuItem<int?>(value: cat.id, child: Text(cat.name)),
          ],
          onChanged: (v) => setState(() => _categoryId = v),
        ),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _locationCtrl,
        maxLength: 160,
        decoration: InputDecoration(labelText: tr('Location (optional)'), prefixIcon: const Icon(Icons.place_outlined), counterText: ''),
      ),
      const SizedBox(height: 16),
      Text(tr('Who can see it'), style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      SegmentedButton<bool>(
        segments: [
          ButtonSegment(value: true, icon: const Icon(Icons.public), label: Text(tr('Public'))),
          ButtonSegment(value: false, icon: const Icon(Icons.lock_outline), label: Text(tr('Only me'))),
        ],
        selected: {_public},
        onSelectionChanged: (s) => setState(() => _public = s.first),
      ),
      const SizedBox(height: 6),
      Text(
        _public ? tr('Public reels are checked by our team before they appear in the feed.') : tr('Private reels are only visible to you.'),
        style: theme.textTheme.bodySmall,
      ),
      const SizedBox(height: 16),
      CheckboxListTile(
        value: _rights,
        onChanged: (v) => setState(() => _rights = v ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
        title: Text(tr('I own this video or have permission to share it, including its music.')),
        subtitle: _triedPublish && !_rights
            ? Text(tr('Please confirm before publishing.'), style: TextStyle(color: theme.colorScheme.error))
            : null,
      ),
    ];
  }

  Widget _trimPanel(ThemeData theme) {
    final total = _duration.inMilliseconds.toDouble();
    final tooLong = _duration > _maxLength;
    return ListView(
      children: [
        Text(
          tooLong
              ? tr('Reels can be up to {sec} seconds. Drag the handles to choose the part to keep.')
                  .replaceAll('{sec}', '${_config.maxDurationSec}')
              : tr('Drag the handles to choose the part to keep.'),
          style: theme.textTheme.bodySmall,
        ),
        RangeSlider(
          min: 0,
          max: total,
          values: RangeValues(_trimStart.inMilliseconds.toDouble(), _trimEnd.inMilliseconds.toDouble()),
          labels: RangeLabels(clock(_trimStart), clock(_trimEnd)),
          onChanged: _setTrim,
        ),
        Row(
          children: [
            _TimeLabel(label: tr('Start'), value: clock(_trimStart)),
            const Spacer(),
            _TimeLabel(label: tr('Length'), value: clock(_length), highlight: true),
            const Spacer(),
            _TimeLabel(label: tr('End'), value: clock(_trimEnd)),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Nudge(tooltip: tr('Start earlier'), icon: Icons.keyboard_double_arrow_left, onTap: () => _nudgeTrim(start: -500)),
            _Nudge(tooltip: tr('Start later'), icon: Icons.keyboard_double_arrow_right, onTap: () => _nudgeTrim(start: 500)),
            const SizedBox(width: 24),
            _Nudge(tooltip: tr('End earlier'), icon: Icons.keyboard_double_arrow_left, onTap: () => _nudgeTrim(end: -500)),
            _Nudge(tooltip: tr('End later'), icon: Icons.keyboard_double_arrow_right, onTap: () => _nudgeTrim(end: 500)),
          ],
        ),
      ],
    );
  }

  void _nudgeTrim({int start = 0, int end = 0}) {
    final total = _duration.inMilliseconds;
    final s = (_trimStart.inMilliseconds + start).clamp(0, total).toDouble();
    final e = (_trimEnd.inMilliseconds + end).clamp(0, total).toDouble();
    if (e > s) _setTrim(RangeValues(s, e));
  }

  Widget _coverPanel(ThemeData theme) {
    final start = _trimStart.inMilliseconds.toDouble();
    final end = math.max(start + 1, (_trimEnd - const Duration(milliseconds: 100)).inMilliseconds.toDouble());
    final value = _cover.inMilliseconds.toDouble().clamp(start, end);
    final axis = _cropAxis;
    return ListView(
      children: [
        Text(tr('Slide to choose the frame shown on your reel before it plays.'), style: theme.textTheme.bodySmall),
        Slider(min: start, max: end, value: value, onChanged: _setCover),
        Center(child: _TimeLabel(label: tr('Cover frame'), value: clock(_cover - _trimStart), highlight: true)),
        if (axis != null) ...[
          const Divider(height: 24),
          Text(tr('Drag to reposition the part of the video kept in frame.'), style: theme.textTheme.bodySmall),
          Slider(
            min: 0,
            max: 100,
            value: axis == 'y' ? _coverFocusY : _coverFocusX,
            onChanged: (v) => setState(() {
              if (axis == 'y') {
                _coverFocusY = v;
              } else {
                _coverFocusX = v;
              }
            }),
          ),
        ],
      ],
    );
  }

  Widget _musicPanel(ThemeData theme) {
    final tracks = ref.watch(reelTracksProvider);
    final track = _track;
    return ListView(
      children: [
        if (track != null) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(child: Icon(Icons.music_note)),
            title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(track.artist),
            trailing: TextButton(onPressed: () => _selectTrack(null), child: Text(tr('Remove'))),
          ),
          _SliderRow(
            label: tr('Song starts at'),
            value: _trackStart.inMilliseconds.toDouble(),
            max: math.max(1, track.durationMs - 1000).toDouble(),
            display: clock(_trackStart),
            onChanged: (v) {
              setState(() => _trackStart = Duration(milliseconds: v.round()));
              _syncMusic(restart: true);
            },
          ),
          _SliderRow(
            label: tr('Music volume'),
            value: _musicVolume,
            max: 100,
            display: '${_musicVolume.round()}%',
            onChanged: (v) {
              setState(() => _musicVolume = v);
              _applyVolumes();
            },
          ),
        ],
        _SliderRow(
          label: tr('Original sound'),
          value: _originalVolume,
          max: 100,
          display: _originalVolume == 0 ? tr('Off') : '${_originalVolume.round()}%',
          onChanged: (v) {
            setState(() => _originalVolume = v);
            _applyVolumes();
          },
        ),
        if (track == null)
          OutlinedButton.icon(
            onPressed: () => _chooseTrack(tracks),
            icon: const Icon(Icons.library_music_outlined),
            label: Text(tr('Add music')),
          )
        else
          TextButton.icon(
            onPressed: () => _chooseTrack(tracks),
            icon: const Icon(Icons.swap_horiz),
            label: Text(tr('Change song')),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            tr('Only songs from our licensed library can be added.'),
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  Future<void> _chooseTrack(AsyncValue<List<ReelTrack>> tracks) async {
    _pausePreview();
    final picked = await showModalBottomSheet<ReelTrack>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const FractionallySizedBox(heightFactor: 0.8, child: _TrackPicker()),
    );
    if (picked != null && mounted) await _selectTrack(picked);
  }
}

/// "1:05" for durations (negative values read as 0).
String clock(Duration d) {
  final s = math.max(0, (d.inMilliseconds / 1000).round());
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

final reelTracksProvider = FutureProvider.autoDispose<List<ReelTrack>>((ref) => ref.watch(reelsRepositoryProvider).tracks());

// ── Steps ─────────────────────────────────────────────────────────────────

class _PickStep extends StatelessWidget {
  const _PickStep({required this.loading, required this.config, required this.onPick});

  final bool loading;
  final ReelConfig config;
  final ValueChanged<ImageSource> onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (loading) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        Icon(Icons.slow_motion_video_rounded, size: 72, color: theme.colorScheme.primary),
        const SizedBox(height: 16),
        Text(tr('Share a short video'), textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(
          tr('Up to {sec} seconds. You can trim it, add music and pick a cover next.')
              .replaceAll('{sec}', '${config.maxDurationSec}'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 32),
        if (!kIsWeb) ...[
          FilledButton.icon(
            onPressed: () => onPick(ImageSource.camera),
            icon: const Icon(Icons.videocam_outlined),
            label: Text(tr('Record a video')),
          ),
          const SizedBox(height: 12),
        ],
        OutlinedButton.icon(
          onPressed: () => onPick(ImageSource.gallery),
          icon: const Icon(Icons.video_library_outlined),
          label: Text(tr('Choose from gallery')),
        ),
        const SizedBox(height: 24),
        Text(
          tr('MP4, MOV or WebM · up to {mb} MB').replaceAll('{mb}', '${config.maxUploadBytes ~/ (1024 * 1024)}'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// The licensed music library with search and a tap-to-listen preview.
class _TrackPicker extends ConsumerStatefulWidget {
  const _TrackPicker();

  @override
  ConsumerState<_TrackPicker> createState() => _TrackPickerState();
}

class _TrackPickerState extends ConsumerState<_TrackPicker> {
  String _query = '';
  String? _playingId;
  VideoPlayerController? _player;

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _listen(ReelTrack track) async {
    final current = _player;
    _player = null;
    await current?.dispose();
    if (_playingId == track.id) {
      setState(() => _playingId = null);
      return;
    }
    final url = ref.read(mediaResolverProvider)(track.url);
    if (url == null) return;
    final player = VideoPlayerController.networkUrl(Uri.parse(url));
    _player = player;
    setState(() => _playingId = track.id);
    try {
      await player.initialize();
      if (_player == player) await player.play();
    } on Exception {
      if (mounted && _player == player) setState(() => _playingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tracks = ref.watch(reelTracksProvider);
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: tr('Search songs, artists or moods'),
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
            ),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: tracks.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => _Note(
              icon: Icons.wifi_off_rounded,
              text: e is ApiException ? e.message : tr("Couldn't load the music library."),
              onRetry: () => ref.invalidate(reelTracksProvider),
            ),
            data: (all) {
              final list = [
                for (final t in all)
                  if (_query.isEmpty || '${t.title} ${t.artist} ${t.mood ?? ''}'.toLowerCase().contains(_query)) t,
              ];
              if (all.isEmpty) return _Note(icon: Icons.music_off_outlined, text: tr('No songs in the library yet.'));
              if (list.isEmpty) return _Note(icon: Icons.search_off, text: tr('No songs match your search.'));
              return ListView.builder(
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final t = list[i];
                  final playing = _playingId == t.id;
                  return ListTile(
                    leading: IconButton.filledTonal(
                      tooltip: playing ? tr('Stop') : tr('Listen'),
                      onPressed: () => _listen(t),
                      icon: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded),
                    ),
                    title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      [t.artist, if (t.mood != null) t.mood!, clock(Duration(milliseconds: t.durationMs))].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: FilledButton(onPressed: () => Navigator.of(context).pop(t), child: Text(tr('Use'))),
                    titleTextStyle: theme.textTheme.titleSmall,
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

// ── Small pieces ──────────────────────────────────────────────────────────

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: muted),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: muted)),
            if (onRetry != null) TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(tr('Retry'))),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontFeatures: [FontFeature.tabularFigures()])),
        ),
      );
}

class _TimeLabel extends StatelessWidget {
  const _TimeLabel({required this.label, required this.value, this.highlight = false});

  final String label, value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: highlight ? theme.colorScheme.primary : null,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _Nudge extends StatelessWidget {
  const _Nudge({required this.tooltip, required this.icon, required this.onTap});

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(tooltip: tooltip, onPressed: onTap, icon: Icon(icon));
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({required this.label, required this.value, required this.max, required this.display, required this.onChanged});

  final String label, display;
  final double value, max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(width: 108, child: Text(label, style: theme.textTheme.bodySmall)),
        Expanded(child: Slider(min: 0, max: max, value: value.clamp(0, max), onChanged: onChanged)),
        SizedBox(
          width: 44,
          child: Text(display, textAlign: TextAlign.end, style: theme.textTheme.labelMedium),
        ),
      ],
    );
  }
}
