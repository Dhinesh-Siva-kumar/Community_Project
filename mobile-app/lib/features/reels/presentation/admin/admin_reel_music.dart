import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/utils/media_url.dart';
import '../../../../core/widgets/async_section.dart';
import '../../../../core/widgets/reason_dialog.dart';
import '../../data/admin_reels_repository.dart';
import 'admin_reels_screen.dart' show adminDate, formatReelDuration;

final adminTracksProvider = FutureProvider.autoDispose<List<AdminTrack>>(
  (ref) => ref.watch(adminReelsRepositoryProvider).tracks(),
);

/// The licensed music library members pick from: listen, switch on/off,
/// edit, remove, and upload new tracks.
class AdminReelMusicTab extends ConsumerStatefulWidget {
  const AdminReelMusicTab({super.key});

  @override
  ConsumerState<AdminReelMusicTab> createState() => _AdminReelMusicTabState();
}

class _AdminReelMusicTabState extends ConsumerState<AdminReelMusicTab> {
  final _query = TextEditingController();
  String? _playingId;
  VideoPlayerController? _player;
  final _busy = <String>{};

  @override
  void dispose() {
    _query.dispose();
    unawaited(_player?.dispose());
    super.dispose();
  }

  Future<void> _togglePlay(AdminTrack t) async {
    final old = _player;
    if (_playingId == t.track.id) {
      setState(() {
        _playingId = null;
        _player = null;
      });
      await old?.dispose();
      return;
    }
    await old?.dispose();
    final url = ref.read(mediaResolverProvider)(t.track.url);
    if (url == null) return;
    final p = VideoPlayerController.networkUrl(Uri.parse(url));
    setState(() {
      _playingId = t.track.id;
      _player = p;
    });
    try {
      await p.initialize();
      if (_player == p) await p.play();
    } catch (_) {
      if (mounted) context.showSnack(tr("Couldn't play this track."), error: true);
      if (mounted && _player == p) setState(() => _playingId = null);
    }
  }

  Future<void> _guard(String id, Future<void> Function() action) async {
    setState(() => _busy.add(id));
    try {
      await action();
      ref.invalidate(adminTracksProvider);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _edit(AdminTrack t) async {
    final saved = await showDialog<_TrackFields>(context: context, builder: (_) => _TrackDialog(existing: t));
    if (saved == null) return;
    await _guard(t.track.id, () async {
      await ref.read(adminReelsRepositoryProvider).updateTrack(
            t.track.id,
            title: saved.title,
            artist: saved.artist,
            mood: saved.mood,
            credit: saved.credit,
            source: saved.source,
            licenceType: saved.licenceType,
          );
      if (mounted) context.showSnack(tr('Track updated'));
    });
  }

  Future<void> _remove(AdminTrack t) async {
    final ok = await confirmAction(
      context,
      title: tr('Remove "{title}"?').replaceAll('{title}', t.track.title),
      message: tr('Members can no longer pick it. Reels that already use it keep their sound.'),
      confirmLabel: tr('Remove'),
      destructive: true,
    );
    if (!ok) return;
    if (_playingId == t.track.id) await _togglePlay(t);
    await _guard(t.track.id, () async {
      await ref.read(adminReelsRepositoryProvider).removeTrack(t.track.id);
      if (mounted) context.showSnack(tr('Track removed'));
    });
  }

  Future<void> _add() async {
    final added = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const _AddTrackScreen()));
    if (added == true) ref.invalidate(adminTracksProvider);
  }

  @override
  Widget build(BuildContext context) {
    final tracks = ref.watch(adminTracksProvider);
    final theme = Theme.of(context);
    final q = _query.text.trim().toLowerCase();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-track',
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: Text(tr('Add track')),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(adminTracksProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            TextField(
              controller: _query,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search),
                hintText: tr('Search songs, artists or moods'),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              tr('Only add music you hold a licence for. Members can only use songs from this library.'),
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            AsyncSection<List<AdminTrack>>(
              value: tracks,
              onRetry: () => ref.invalidate(adminTracksProvider),
              data: (list) {
                final shown = q.isEmpty
                    ? list
                    : list
                        .where((t) => '${t.track.title} ${t.track.artist} ${t.track.mood ?? ''}'.toLowerCase().contains(q))
                        .toList();
                if (list.isEmpty) {
                  return EmptyHint(message: tr('No songs in the library yet.'), icon: Icons.library_music_outlined);
                }
                if (shown.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(tr('No songs match your search.'), textAlign: TextAlign.center),
                  );
                }
                final active = list.where((t) => t.isActive).length;
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(
                    tr('{n} tracks · {a} on').replaceAll('{n}', '${list.length}').replaceAll('{a}', '$active'),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 6),
                  for (final t in shown)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: IconButton.filledTonal(
                          tooltip: _playingId == t.track.id ? tr('Stop') : tr('Listen'),
                          onPressed: () => _togglePlay(t),
                          icon: Icon(_playingId == t.track.id ? Icons.stop_rounded : Icons.play_arrow_rounded),
                        ),
                        title: Text(
                          t.track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: t.isActive ? null : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(
                            [
                              t.track.artist,
                              if (t.track.durationMs > 0) formatReelDuration(t.track.durationMs),
                              ?t.track.mood,
                              if (!t.isActive) tr('Off'),
                            ].join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (t.licenceType != null || t.needsLicenceInfo)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Wrap(spacing: 6, runSpacing: 4, children: [
                                if (t.licenceType != null)
                                  _Pill(label: tr(t.licenceType!.label)),
                                if (t.needsLicenceInfo)
                                  _Pill(label: tr('Needs licence info'), danger: true),
                              ]),
                            ),
                          if (t.source != null || t.addedBy != null || t.createdAt != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                [
                                  ?t.source,
                                  if (t.addedBy != null) tr('Added by {name}').replaceAll('{name}', t.addedBy!.displayName ?? '—'),
                                  if (t.createdAt != null) adminDate(t.createdAt!),
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                        ]),
                        trailing: _busy.contains(t.track.id)
                            ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                            : Row(mainAxisSize: MainAxisSize.min, children: [
                                Switch(
                                  value: t.isActive,
                                  onChanged: (on) => _guard(
                                    t.track.id,
                                    () => ref.read(adminReelsRepositoryProvider).updateTrack(t.track.id, isActive: on),
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: tr('More'),
                                  onSelected: (a) => a == 'edit' ? _edit(t) : _remove(t),
                                  itemBuilder: (_) => [
                                    PopupMenuItem(value: 'edit', child: Text(tr('Edit'))),
                                    PopupMenuItem(value: 'remove', child: Text(tr('Remove'))),
                                  ],
                                ),
                              ]),
                      ),
                    ),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}

typedef _TrackFields = ({String title, String artist, String mood, String credit, String source, ReelTrackLicenceType licenceType});

class _Pill extends StatelessWidget {
  const _Pill({required this.label, this.danger = false});

  final String label;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: danger ? scheme.errorContainer : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: danger ? scheme.onErrorContainer : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _TrackDialog extends StatefulWidget {
  const _TrackDialog({required this.existing});

  final AdminTrack existing;

  @override
  State<_TrackDialog> createState() => _TrackDialogState();
}

class _TrackDialogState extends State<_TrackDialog> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing.track.title);
  late final _artist = TextEditingController(text: widget.existing.track.artist);
  late final _mood = TextEditingController(text: widget.existing.track.mood ?? '');
  late final _credit = TextEditingController(text: widget.existing.track.credit ?? '');
  late final _source = TextEditingController(text: widget.existing.source ?? '');
  ReelTrackLicenceType? _licenceType;

  @override
  void initState() {
    super.initState();
    _licenceType = widget.existing.licenceType;
  }

  @override
  void dispose() {
    for (final c in [_title, _artist, _mood, _credit, _source]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('Edit track')),
        content: Form(
          key: _form,
          child: SingleChildScrollView(
            child: _TrackFieldsColumn(
              title: _title,
              artist: _artist,
              mood: _mood,
              credit: _credit,
              source: _source,
              licenceType: _licenceType,
              onLicenceType: (v) => setState(() => _licenceType = v),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Cancel'))),
          FilledButton(
            onPressed: () {
              final licenceType = _licenceType;
              if (!_form.currentState!.validate() || licenceType == null) return;
              if (licenceType == ReelTrackLicenceType.ccBy && _credit.text.trim().isEmpty) return;
              Navigator.of(context).pop((
                title: _title.text.trim(),
                artist: _artist.text.trim(),
                mood: _mood.text.trim(),
                credit: _credit.text.trim(),
                source: _source.text.trim(),
                licenceType: licenceType,
              ));
            },
            child: Text(tr('Save')),
          ),
        ],
      );
}

class _TrackFieldsColumn extends StatelessWidget {
  const _TrackFieldsColumn({
    required this.title,
    required this.artist,
    required this.mood,
    required this.credit,
    required this.source,
    required this.licenceType,
    required this.onLicenceType,
  });

  final TextEditingController title, artist, mood, credit, source;
  final ReelTrackLicenceType? licenceType;
  final ValueChanged<ReelTrackLicenceType?> onLicenceType;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(
          controller: title,
          maxLength: 120,
          decoration: InputDecoration(labelText: tr('Title'), counterText: ''),
          validator: (v) => (v ?? '').trim().isEmpty ? tr('Required') : null,
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: artist,
          maxLength: 120,
          decoration: InputDecoration(labelText: tr('Artist'), counterText: ''),
          validator: (v) => (v ?? '').trim().isEmpty ? tr('Required') : null,
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: mood,
          maxLength: 40,
          decoration: InputDecoration(labelText: tr('Mood (optional)'), hintText: tr('e.g. Happy, Calm'), counterText: ''),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: source,
          maxLength: 200,
          decoration: InputDecoration(labelText: tr('Source / provider'), hintText: tr('e.g. Epidemic Sound, Artlist, original recording'), counterText: ''),
          validator: (v) => (v ?? '').trim().isEmpty ? tr('Required') : null,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<ReelTrackLicenceType>(
          initialValue: licenceType,
          decoration: InputDecoration(labelText: tr('Licence type')),
          items: [for (final t in ReelTrackLicenceType.values) DropdownMenuItem(value: t, child: Text(tr(t.label)))],
          onChanged: onLicenceType,
          validator: (v) => v == null ? tr('Required') : null,
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: credit,
          maxLength: 400,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: licenceType == ReelTrackLicenceType.ccBy ? tr('Licence credit') : tr('Licence credit (optional)'),
            hintText: tr('Shown on reels that use it, e.g. for Creative Commons tracks'),
            counterText: '',
          ),
          validator: (v) => licenceType == ReelTrackLicenceType.ccBy && (v ?? '').trim().isEmpty
              ? tr('A licence credit is required for CC BY tracks.')
              : null,
        ),
      ]);
}

class _AddTrackScreen extends ConsumerStatefulWidget {
  const _AddTrackScreen();

  @override
  ConsumerState<_AddTrackScreen> createState() => _AddTrackScreenState();
}

class _AddTrackScreenState extends ConsumerState<_AddTrackScreen> {
  static const _maxBytes = 25 * 1024 * 1024;
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _artist = TextEditingController();
  final _mood = TextEditingController();
  final _credit = TextEditingController();
  final _source = TextEditingController();
  ReelTrackLicenceType? _licenceType;
  PlatformFile? _file;
  bool _licensed = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_title, _artist, _mood, _credit, _source]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['mp3', 'm4a', 'aac', 'wav', 'ogg']);
      if (f == null || !mounted) return;
      final size = await f.length() ?? 0;
      if (size > _maxBytes) {
        setState(() => _error = tr('This file is too large (max 25 MB).'));
        return;
      }
      setState(() {
        _file = f;
        _error = null;
        if (_title.text.trim().isEmpty) {
          final base = f.name.contains('.') ? f.name.substring(0, f.name.lastIndexOf('.')) : f.name;
          _title.text = base.replaceAll(RegExp(r'[_\-]+'), ' ').trim();
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = tr("Couldn't open the file picker."));
    }
  }

  Future<void> _save() async {
    final f = _file;
    if (f == null) {
      setState(() => _error = tr('Choose an audio file first.'));
      return;
    }
    final licenceType = _licenceType;
    if (!_form.currentState!.validate() || licenceType == null) return;
    if (licenceType == ReelTrackLicenceType.ccBy && _credit.text.trim().isEmpty) return;
    if (!_licensed) {
      setState(() => _error = tr('Please confirm you hold a licence for this track.'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final bytes = await f.readAsBytes();
      await ref.read(adminReelsRepositoryProvider).createTrack(
            bytes: bytes,
            filename: f.name,
            title: _title.text,
            artist: _artist.text,
            mood: _mood.text,
            credit: _credit.text,
            source: _source.text,
            licenceType: licenceType,
          );
      if (!mounted) return;
      context.showSnack(tr('Track added'));
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Add track'))),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            OutlinedButton.icon(
              onPressed: _saving ? null : _pick,
              icon: const Icon(Icons.audio_file_outlined),
              label: Text(_file == null ? tr('Choose audio file') : _file!.name, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(height: 4),
            Text(tr('MP3, M4A, AAC, WAV or OGG · up to 25 MB'), style: theme.textTheme.bodySmall),
            const SizedBox(height: 16),
            _TrackFieldsColumn(
              title: _title,
              artist: _artist,
              mood: _mood,
              credit: _credit,
              source: _source,
              licenceType: _licenceType,
              onLicenceType: (v) => setState(() => _licenceType = v),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _licensed,
              onChanged: (v) => setState(() => _licensed = v ?? false),
              title: Text(tr('We hold a licence to let members use this track in their reels.')),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onPrimary))
                  : const Icon(Icons.upload),
              label: Text(tr('Upload track')),
            ),
          ]),
        ),
      ),
    );
  }
}
