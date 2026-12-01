import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/widgets/network_image_box.dart';
import '../../data/reels_repository.dart';
import '../../domain/reel.dart';

final reelCategoriesProvider =
    FutureProvider.autoDispose<List<ReelCategory>>((ref) => ref.watch(reelsRepositoryProvider).categories());

/// Caption, hashtags, category, location, visibility and the rights check,
/// then Save draft / Publish. Shows the processing state of the video.
class ReelDetailsForm extends ConsumerStatefulWidget {
  const ReelDetailsForm({
    super.key,
    required this.reel,
    required this.config,
    required this.onSubmit,
    required this.onRetryProcessing,
    this.onStartOver,
  });

  final Reel reel;
  final ReelConfig config;

  /// Saves the details, then publishes when [publish] is true.
  final Future<void> Function(ReelDetails details, {required bool publish}) onSubmit;
  final VoidCallback onRetryProcessing;

  /// Pick another video (new reels only).
  final VoidCallback? onStartOver;

  @override
  ConsumerState<ReelDetailsForm> createState() => _ReelDetailsFormState();
}

class _ReelDetailsFormState extends ConsumerState<ReelDetailsForm> {
  late final _caption = TextEditingController(text: widget.reel.caption);
  late final _location = TextEditingController(text: widget.reel.location ?? '');
  final _tag = TextEditingController();
  late List<String> _tags = [...widget.reel.hashtags];
  late int? _categoryId = widget.reel.category?.id;
  late bool _public = widget.reel.isPublic;
  bool _rights = false;
  bool _triedPublish = false;
  String? _tagError;
  String? _busy; // 'draft' | 'publish'

  @override
  void dispose() {
    _caption.dispose();
    _location.dispose();
    _tag.dispose();
    super.dispose();
  }

  /// Turns the typed text into chips (space, comma or Enter ends a tag).
  void _commitTag() {
    final parts = _tag.text.split(RegExp(r'[\s,]+')).map((t) => t.replaceFirst(RegExp(r'^#+'), '')).where((t) => t.isNotEmpty);
    String? error;
    final next = [..._tags];
    for (final t in parts) {
      if (!reelHashtagPattern.hasMatch(t)) {
        error = tr('Hashtags can only have letters, numbers and _.');
        continue;
      }
      if (next.length >= widget.config.maxHashtags) {
        error = tr('Up to {n} hashtags.').replaceAll('{n}', '${widget.config.maxHashtags}');
        break;
      }
      if (!next.any((x) => x.toLowerCase() == t.toLowerCase())) next.add(t);
    }
    setState(() {
      _tags = next;
      _tagError = error;
      if (error == null) _tag.clear();
    });
  }

  ReelDetails get _details => ReelDetails(
        caption: _caption.text,
        hashtags: _tags,
        categoryId: _categoryId,
        location: _location.text,
        isPublic: _public,
      );

  Future<void> _submit({required bool publish}) async {
    _commitTag();
    if (_tagError != null || _busy != null) return;
    if (_public && _categoryId == null) {
      setState(() => _triedPublish = true);
      return;
    }
    if (publish) {
      setState(() => _triedPublish = true);
      if (!_rights) return;
    }
    setState(() => _busy = publish ? 'publish' : 'draft');
    try {
      await widget.onSubmit(_details, publish: publish);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reel = widget.reel;
    final categories = ref.watch(reelCategoriesProvider);
    final failed = reel.status == ReelStatus.failed;
    final alreadyLive = reel.status == ReelStatus.approved || reel.status == ReelStatus.pending || reel.status == ReelStatus.hidden;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _StatusCard(reel: reel, onRetry: widget.onRetryProcessing, onStartOver: widget.onStartOver),
        const SizedBox(height: 16),
        TextField(
          controller: _caption,
          maxLength: widget.config.captionMaxLength,
          minLines: 2,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: tr('Caption'), hintText: tr('What is this reel about?'), alignLabelWithHint: true),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _tag,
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
            initialValue: list.any((c) => c.id == _categoryId) ? _categoryId : null,
            decoration: InputDecoration(
              labelText: _public ? tr('Category *') : tr('Category'),
              errorText: _triedPublish && _public && _categoryId == null ? tr('A category is required for public reels.') : null,
            ),
            items: [
              if (!_public) DropdownMenuItem<int?>(value: null, child: Text(tr('No category'))),
              for (final c in list) DropdownMenuItem<int?>(value: c.id, child: Text(c.name)),
            ],
            onChanged: (v) => setState(() => _categoryId = v),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _location,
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
        if (!alreadyLive) ...[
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
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy != null ? null : () => _submit(publish: false),
                child: _busy == 'draft' ? const _Spinner() : Text(alreadyLive ? tr('Save changes') : tr('Save draft')),
              ),
            ),
            if (!alreadyLive) ...[
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _busy != null || failed ? null : () => _submit(publish: true),
                  child: _busy == 'publish' ? const _Spinner() : Text(tr('Publish')),
                ),
              ),
            ],
          ],
        ),
        if (alreadyLive && reel.status == ReelStatus.approved && reel.isPublic) ...[
          const SizedBox(height: 8),
          Text(
            tr('Changing the caption, hashtags, category or location sends a public reel back for review.'),
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));
}

/// Processing / ready / failed, with the cover once it exists.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.reel, required this.onRetry, this.onStartOver});

  final Reel reel;
  final VoidCallback onRetry;
  final VoidCallback? onStartOver;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (icon, color, title, body) = switch (reel.status) {
      ReelStatus.processing => (
          Icons.hourglass_top_rounded,
          scheme.primary,
          tr('Processing your video…'),
          tr("This usually takes under a minute. You can fill in the details meanwhile, or leave — we'll notify you when it's ready."),
        ),
      ReelStatus.failed => (
          Icons.error_outline,
          scheme.error,
          tr("Your video couldn't be processed"),
          tr('Try again, or choose a different video.'),
        ),
      ReelStatus.rejected => (
          Icons.block,
          scheme.error,
          tr('Not approved'),
          reel.rejectionReason?.trim().isNotEmpty ?? false
              ? '${tr('Reason')}: ${reel.rejectionReason!.trim()}'
              : tr('You can edit it and publish again.'),
        ),
      ReelStatus.pending => (Icons.pending_outlined, scheme.primary, tr('Pending review'), tr('Our team will check it soon.')),
      _ => (Icons.check_circle_outline, const Color(0xFF16A34A), tr('Video ready'), tr('Add the details and publish.')),
    };
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 64,
                height: 112,
                child: reel.coverUrl != null
                    ? NetworkImageBox(path: reel.coverUrl, fallbackIcon: Icons.movie_outlined)
                    : ColoredBox(
                        color: Colors.black,
                        child: Center(
                          child: reel.status == ReelStatus.processing
                              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70))
                              : const Icon(Icons.movie_outlined, color: Colors.white38),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: color, size: 20),
                      const SizedBox(width: 6),
                      Expanded(child: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(body, style: theme.textTheme.bodySmall),
                  if (reel.durationMs != null) ...[
                    const SizedBox(height: 4),
                    Text('${(reel.durationMs! / 1000).round()}s', style: theme.textTheme.labelSmall),
                  ],
                  if (reel.status == ReelStatus.failed)
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(tr('Try again'))),
                        if (onStartOver != null) TextButton(onPressed: onStartOver, child: Text(tr('Choose another video'))),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
