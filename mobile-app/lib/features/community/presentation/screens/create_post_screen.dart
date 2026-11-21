import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tamilya/core/i18n/i18n.dart';
import 'package:tamilya/features/chat/presentation/emoji_panel.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/widgets/async_section.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../../../core/widgets/form_scaffold.dart';
import '../../../../core/widgets/loading_button.dart';
import '../../../../core/widgets/network_image_box.dart';
import '../../../feed/domain/entities/post.dart';
import '../../../feed/presentation/widgets/post_card.dart';
import '../../data/repositories/community_repository_impl.dart';
import '../../domain/entities/community.dart';
import '../controllers/community_controllers.dart';

/// Lets the user pick images; overridable in tests.
final imagePickerProvider = Provider<ImagePicker>((ref) => ImagePicker());

/// Compose a post for a community, or edit [existing]. Pops `true` once saved.
/// Photos and a video are mutually exclusive, like on the web.
class CreatePostScreen extends ConsumerStatefulWidget {
  const CreatePostScreen({super.key, required this.communityId, this.existing});

  final String communityId;
  final Post? existing;

  /// Same limits as the web composer / backend multer config.
  static const minLength = 3;
  static const maxLength = 2000;
  static const maxImages = 10;

  @override
  ConsumerState<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends ConsumerState<CreatePostScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _content = TextEditingController(text: widget.existing?.content);
  late PostType _type = widget.existing?.type ?? PostType.general;
  late final _keptImages = [...?widget.existing?.images];
  late String? _keptVideo = widget.existing?.video;
  final _images = <PickedImage>[];
  PickedVideo? _video;
  bool _submitting = false;
  String? _error;

  bool get _editing => widget.existing != null;
  int get _imageCount => _keptImages.length + _images.length;
  bool get _hasVideo => _video != null || _keptVideo != null;

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool camera}) async {
    final picker = ref.read(imagePickerProvider);
    final remaining = CreatePostScreen.maxImages - _imageCount;
    if (remaining <= 0) return;
    try {
      final files = camera
          ? [?await picker.pickImage(source: ImageSource.camera, imageQuality: 85)]
          : await picker.pickMultiImage(imageQuality: 85, limit: remaining > 1 ? remaining : null);
      final picked = [
        for (final f in files.take(remaining)) PickedImage(name: f.name, bytes: await f.readAsBytes()),
      ];
      if (mounted && picked.isNotEmpty) setState(() => _images.addAll(picked));
    } on Exception {
      if (mounted) setState(() => _error = 'Could not open your photos. Check the app permissions.');
    }
  }

  Future<void> _pickVideo() async {
    try {
      final f = await ref
          .read(imagePickerProvider)
          .pickVideo(source: ImageSource.gallery, maxDuration: const Duration(seconds: 120));
      if (f == null) return;
      final name = f.name.toLowerCase();
      if (!name.endsWith('.mp4') && !name.endsWith('.webm')) {
        if (mounted) setState(() => _error = 'Only MP4 or WebM videos can be posted.');
        return;
      }
      final bytes = await f.readAsBytes();
      if (bytes.length > PickedVideo.maxBytes) {
        if (mounted) setState(() => _error = 'Videos must be 100 MB or smaller.');
        return;
      }
      if (mounted) setState(() => _video = PickedVideo(name: f.name, bytes: bytes));
    } on Exception {
      if (mounted) setState(() => _error = 'Could not open your videos.');
    }
  }

  String? _validate(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Write something to post';
    if (text.length < CreatePostScreen.minLength) {
      return 'At least ${CreatePostScreen.minLength} characters';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final repo = ref.read(communityRepositoryProvider);
    try {
      if (_editing) {
        await repo.updatePost(
          widget.existing!.id,
          content: _content.text,
          type: _type,
          keepImages: _keptImages,
          newImages: List.of(_images),
          keepVideo: _keptVideo,
          newVideo: _video,
        );
      } else {
        await repo.createPost(
          communityId: widget.communityId,
          content: _content.text,
          type: _type,
          images: List.of(_images),
          video: _video,
        );
      }
      if (mounted) context.pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final community = ref.watch(communityDetailProvider(widget.communityId));
    if (!community.hasValue) {
      return Scaffold(
        appBar: AppBar(title: Text(_editing ? 'Edit post' : 'New post')),
        body: community.hasError
            ? ErrorView(
                message: AsyncSection.errorMessage(community.error),
                onRetry: () => ref.invalidate(communityDetailProvider(widget.communityId)),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    }
    final c = community.requireValue;
    final theme = Theme.of(context);
    final canAddImages = _imageCount < CreatePostScreen.maxImages && !_submitting && !_hasVideo;
    final types = {...c.postTypes, _type}.toList();

    return FormScaffold(
      title: _editing ? 'Edit post' : 'New post',
      children: [
        Text(tr('Posting in ${c.name}'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          _editing
              ? 'Edits to a rejected or "needs info" post send it back for review.'
              : 'Posts are reviewed by an admin before others can see them.',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (types.length > 1) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final t in types)
                      ChoiceChip(
                        label: Text(tr(t.label)),
                        selected: _type == t,
                        selectedColor: (PostCard.typeColor(t) ?? theme.colorScheme.primary).withValues(alpha: 0.2),
                        onSelected: _submitting ? null : (_) => setState(() => _type = t),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _content,
                enabled: !_submitting,
                minLines: 5,
                maxLines: 12,
                maxLength: CreatePostScreen.maxLength,
                validator: _validate,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: tr('Share news, ask for help, or start a conversation…'),
                  alignLabelWithHint: true,
                  suffixIcon: IconButton(
                    tooltip: tr('Emoji'),
                    onPressed: _submitting ? null : () => showEmojiSheet(context, _content, maxLength: CreatePostScreen.maxLength),
                    icon: const Icon(Icons.emoji_emotions_outlined),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (_hasVideo)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.videocam_outlined),
            title: Text(_video?.name ?? 'Current video'),
            subtitle: Text(_video == null ? 'Attached' : '${(_video!.bytes.length / 1048576).toStringAsFixed(1)} MB'),
            trailing: IconButton(
              tooltip: tr('Remove video'),
              icon: const Icon(Icons.close),
              onPressed: _submitting
                  ? null
                  : () => setState(() {
                        _video = null;
                        _keptVideo = null;
                      }),
            ),
          )
        else ...[
          Text(tr('Photos ($_imageCount/${CreatePostScreen.maxImages})'), style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, path) in _keptImages.indexed)
                _Thumb(
                  image: NetworkImageBox(path: path, width: 84, height: 84, borderRadius: BorderRadius.circular(10)),
                  onRemove: _submitting ? null : () => setState(() => _keptImages.removeAt(i)),
                ),
              for (final (i, img) in _images.indexed)
                _Thumb(
                  image: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(img.bytes, width: 84, height: 84, fit: BoxFit.cover),
                  ),
                  onRemove: _submitting ? null : () => setState(() => _images.removeAt(i)),
                ),
              if (canAddImages)
                _AddTile(icon: Icons.add_photo_alternate_outlined, label: tr('Gallery'), onTap: () => _pick(camera: false)),
              if (canAddImages && !kIsWeb)
                _AddTile(icon: Icons.photo_camera_outlined, label: tr('Camera'), onTap: () => _pick(camera: true)),
              if (_imageCount == 0 && !_submitting)
                _AddTile(icon: Icons.video_library_outlined, label: tr('Video'), onTap: _pickVideo),
            ],
          ),
        ],
        if (_error != null) ...[const SizedBox(height: 16), ErrorBanner(message: _error!)],
        const SizedBox(height: 24),
        LoadingButton(label: _editing ? 'Save changes' : 'Post', loading: _submitting, onPressed: _submit),
      ],
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.image, required this.onRemove});

  final Widget image;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          image,
          Positioned(
            top: 2,
            right: 2,
            child: IconButton.filledTonal(
              tooltip: tr('Remove photo'),
              visualDensity: VisualDensity.compact,
              iconSize: 16,
              onPressed: onRemove,
              icon: const Icon(Icons.close),
            ),
          ),
        ],
      );
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox(
          width: 84,
          height: 84,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: scheme.onSurfaceVariant),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}
