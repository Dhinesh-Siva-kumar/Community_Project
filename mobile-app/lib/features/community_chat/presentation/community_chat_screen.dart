import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../chat/data/chat_repository.dart';
import '../../chat/presentation/chat_thread_screen.dart' show SharedReelBubble, chatDayLabel;
import '../../chat/presentation/chat_widgets.dart';
import '../../chat/presentation/emoji_panel.dart';
import '../../community/presentation/screens/create_post_screen.dart' show imagePickerProvider;
import '../../reels/domain/reel.dart' show ReelReportReason;
import '../data/community_chat_repository.dart';
import '../data/community_chat_socket.dart';

/// The group chat of one community: live messages from every member with
/// replies, @mentions, typing hints, "seen by", photos / videos / documents,
/// editing and deleting your own messages, and moderation for the community
/// owner and admins.
class CommunityChatScreen extends ConsumerStatefulWidget {
  const CommunityChatScreen({super.key, required this.communityId, this.title});

  final String communityId;
  final String? title;

  @override
  ConsumerState<CommunityChatScreen> createState() => _CommunityChatScreenState();
}

class _CommunityChatScreenState extends ConsumerState<CommunityChatScreen> with WidgetsBindingObserver {
  static const _videoMaxBytes = 50 * 1024 * 1024;
  static const _fileMaxBytes = 20 * 1024 * 1024;
  static const _videoMimes = {'mp4': 'video/mp4', 'webm': 'video/webm', 'mov': 'video/quicktime'};
  static const _fileMimes = {
    'pdf': 'application/pdf',
    'doc': 'application/msword',
    'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls': 'application/vnd.ms-excel',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'ppt': 'application/vnd.ms-powerpoint',
    'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'txt': 'text/plain',
    'csv': 'text/csv',
    'zip': 'application/zip',
  };

  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _subs = <StreamSubscription<Object?>>[];

  /// Oldest first.
  List<CommunityChatMessage>? _messages;
  Object? _error;
  bool _hasOlder = false;
  bool _loadingOlder = false;
  bool _sending = false;
  bool _showJump = false;
  bool _emojiOpen = false;
  int _unseen = 0;
  double? _uploadProgress;
  CommunityChatMessage? _editing;
  CommunityChatMessage? _replyTo;
  String _draft = '';

  /// Members @mentioned in the text being typed (id -> name).
  final _mentions = <String, String>{};
  List<CommunityChatMember> _suggestions = const [];
  Timer? _mentionTimer;

  /// Who is typing right now (id -> name), each expiring after a few seconds.
  final _typingNames = <String, String>{};
  final _typingTimers = <String, Timer>{};
  DateTime _lastTypingSent = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastRead = DateTime.fromMillisecondsSinceEpoch(0);

  CommunityChatRepository get _repo => ref.read(communityChatRepositoryProvider);
  CommunityChatSocket get _socket => ref.read(communityChatSocketProvider);
  String get _id => widget.communityId;
  String? get _me => ref.read(currentUserProvider)?.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    });
    _scroll.addListener(_onScroll);
    _input.addListener(_onTextChanged);
    final socket = _socket..join(_id);
    _subs.addAll([
      socket.messages.listen((m) {
        if (m.communityId != _id || !mounted) return;
        final mine = m.senderId == _me;
        _add(m, scroll: mine || _nearBottom);
        if (!mine) {
          _markRead();
          _typingStopped(m.senderId);
        }
      }),
      socket.updates.listen((m) {
        if (m.communityId == _id) _replace(m);
      }),
      socket.reads.listen((r) {
        if (r.communityId != _id || r.readerId == _me || !mounted) return;
        final list = _messages;
        final readAt = r.readAt;
        if (list == null || readAt == null) return;
        // Count a reader once: only messages that this read newly covered.
        setState(() {
          _messages = [
            for (final m in list)
              m.senderId == _me &&
                      m.createdAt != null &&
                      !m.createdAt!.isAfter(readAt) &&
                      (r.previousReadAt == null || m.createdAt!.isAfter(r.previousReadAt!))
                  ? m.copyWith(seenCount: m.seenCount + 1)
                  : m,
          ];
        });
      }),
      socket.typing.listen((t) {
        if (t.communityId != _id || t.userId == _me || !mounted) return;
        if (t.typing) {
          _typingTimers[t.userId]?.cancel();
          setState(() => _typingNames[t.userId] = t.name ?? tr('Someone'));
          // A lost "stopped typing" event must not leave the hint stuck.
          _typingTimers[t.userId] = Timer(const Duration(seconds: 5), () => _typingStopped(t.userId));
        } else {
          _typingStopped(t.userId);
        }
      }),
      socket.closed.listen((id) {
        if (id == _id) _refreshState();
      }),
      socket.banned.listen((id) {
        if (id == _id) _refreshState();
      }),
      socket.reconnections.listen((_) => unawaited(_load())),
    ]);
    unawaited(_load(initial: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _socket.join(_id);
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTyping();
    _socket.leave(_id);
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    for (final t in _typingTimers.values) {
      t.cancel();
    }
    _mentionTimer?.cancel();
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _refreshState() {
    ref.invalidate(communityChatStateProvider(_id));
  }

  void _typingStopped(String userId) {
    _typingTimers.remove(userId)?.cancel();
    if (mounted && _typingNames.remove(userId) != null) setState(() {});
  }

  // ── Loading ──────────────────────────────────────────────────────────────

  Future<void> _load({bool initial = false}) async {
    try {
      final msgs = await _repo.messages(_id);
      if (!mounted) return;
      setState(() {
        final older = (_messages ?? const <CommunityChatMessage>[]).where((m) => !msgs.any((x) => x.id == m.id));
        final first = msgs.isEmpty ? null : msgs.first.createdAt;
        _messages = [
          ...older.where((m) => first == null || (m.createdAt != null && m.createdAt!.isBefore(first))),
          ...msgs,
        ];
        if (initial) _hasOlder = msgs.length >= communityChatPageSize;
        _error = null;
      });
      _markRead();
    } catch (e) {
      if (mounted && initial) setState(() => _error = e);
    }
  }

  Future<void> _loadOlder() async {
    final list = _messages;
    if (_loadingOlder || !_hasOlder || list == null || list.isEmpty) return;
    setState(() => _loadingOlder = true);
    try {
      final page = await _repo.messages(_id, beforeId: list.first.id);
      if (!mounted) return;
      setState(() {
        final known = list.map((m) => m.id).toSet();
        _messages = [...page.where((m) => !known.contains(m.id)), ...list];
        _hasOlder = page.length >= communityChatPageSize;
      });
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  /// Tells the server this user has caught up (throttled; the server advances a per-member cursor).
  void _markRead() {
    final now = DateTime.now();
    if (now.difference(_lastRead) < const Duration(seconds: 2)) return;
    _lastRead = now;
    unawaited(_repo.markRead(_id).then((_) {
      ref.invalidate(communityChatStateProvider(_id));
    }, onError: (Object _) {}));
  }

  // ── Live list ────────────────────────────────────────────────────────────

  bool get _nearBottom => !_scroll.hasClients || _scroll.position.pixels < 120;

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    if (pos.pixels > pos.maxScrollExtent - 300) unawaited(_loadOlder());
    final show = pos.pixels > 400;
    if (show != _showJump || (!show && _unseen > 0)) {
      setState(() {
        _showJump = show;
        if (!show) _unseen = 0;
      });
    }
  }

  void _replace(CommunityChatMessage m) {
    final list = _messages;
    if (list == null || !mounted) return;
    setState(() => _messages = [for (final x in list) x.id == m.id ? m : x]);
  }

  void _add(CommunityChatMessage m, {bool scroll = true}) {
    final list = _messages ?? const <CommunityChatMessage>[];
    if (list.any((x) => x.id == m.id)) return;
    setState(() {
      _messages = [...list, m];
      if (!scroll) _unseen++;
    });
    if (scroll) _toBottom();
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut));
      });

  // ── Composer: typing, mentions, sending ──────────────────────────────────

  void _onTextChanged() {
    setState(() {});
    final text = _input.text;
    if (_editing == null) {
      final now = DateTime.now();
      if (text.isNotEmpty && now.difference(_lastTypingSent) > const Duration(milliseconds: 2500)) {
        _lastTypingSent = now;
        _socket.setTyping(_id, typing: true);
      } else if (text.isEmpty) {
        _stopTyping();
      }
    }
    _updateMentionQuery();
  }

  void _stopTyping() {
    if (_lastTypingSent.millisecondsSinceEpoch == 0) return;
    _lastTypingSent = DateTime.fromMillisecondsSinceEpoch(0);
    _socket.setTyping(_id, typing: false);
  }

  /// The partial "@name" just before the cursor, or null when the cursor is not in one.
  ({int start, String query})? _mentionToken() {
    final sel = _input.selection;
    final text = _input.text;
    if (!sel.isValid || !sel.isCollapsed || sel.baseOffset > text.length) return null;
    final before = text.substring(0, sel.baseOffset);
    final at = before.lastIndexOf('@');
    if (at < 0 || (at > 0 && !RegExp(r'\s').hasMatch(before[at - 1]))) return null;
    final query = before.substring(at + 1);
    if (query.length > 25 || query.contains('\n')) return null;
    return (start: at, query: query);
  }

  void _updateMentionQuery() {
    final token = _mentionToken();
    _mentionTimer?.cancel();
    if (token == null) {
      if (_suggestions.isNotEmpty) setState(() => _suggestions = const []);
      return;
    }
    _mentionTimer = Timer(const Duration(milliseconds: 250), () async {
      try {
        final found = await _repo.mentionable(_id, token.query);
        if (mounted && _mentionToken()?.query == token.query) setState(() => _suggestions = found);
      } catch (_) {
        if (mounted) setState(() => _suggestions = const []);
      }
    });
  }

  void _pickMention(CommunityChatMember m) {
    final token = _mentionToken();
    if (token == null) return;
    final text = _input.text;
    final end = _input.selection.baseOffset;
    final insert = '@${m.name} ';
    _mentions[m.id] = m.name;
    _input.value = TextEditingValue(
      text: text.replaceRange(token.start, end, insert),
      selection: TextSelection.collapsed(offset: token.start + insert.length),
    );
    setState(() => _suggestions = const []);
  }

  /// Mentions still present in [text] (deleting the "@name" drops the mention).
  List<String> _mentionIdsFor(String text) =>
      [for (final e in _mentions.entries) if (text.contains('@${e.value}')) e.key];

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    final editing = _editing;
    final reply = _replyTo;
    final ids = _mentionIdsFor(text);
    setState(() => _sending = true);
    try {
      if (editing != null) {
        if (text != editing.text) _replace(await _repo.edit(_id, editing.id, text, mentionIds: ids));
        _cancelEdit();
      } else {
        final m = await _socket.send(_repo, _id, text, replyToId: reply?.id, mentionIds: ids);
        _input.clear();
        _mentions.clear();
        _add(m);
        _stopTyping();
        if (mounted) setState(() => _replyTo = null);
      }
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } catch (_) {
      if (mounted) context.showSnack(tr("Couldn't send your message — please try again."), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _cancelEdit() {
    setState(() => _editing = null);
    _input.value = TextEditingValue(text: _draft, selection: TextSelection.collapsed(offset: _draft.length));
    _draft = '';
    _mentions.clear();
  }

  void _toggleEmoji() {
    if (_emojiOpen) {
      setState(() => _emojiOpen = false);
      _focus.requestFocus();
    } else {
      _focus.unfocus();
      setState(() => _emojiOpen = true);
    }
  }

  void _pickEmoji(String emoji) => insertEmoji(_input, emoji, maxLength: 2000);

  // ── Attachments ──────────────────────────────────────────────────────────

  static String _extOf(String name) => name.contains('.') ? name.split('.').last.toLowerCase() : '';

  Future<void> _showAttachSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_outlined),
              title: Text(tr('Photo')),
              onTap: () => Navigator.of(context).pop('photo'),
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: Text(tr('Video')),
              onTap: () => Navigator.of(context).pop('video'),
            ),
            ListTile(
              leading: const Icon(Icons.insert_drive_file_outlined),
              title: Text(tr('Document')),
              onTap: () => Navigator.of(context).pop('file'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'photo':
        await _pickPhoto();
      case 'video':
        await _pickVideo();
      case 'file':
        await _pickDocument();
    }
  }

  Future<void> _pickPhoto() async {
    ImageSource? source = ImageSource.gallery;
    if (!kIsWeb) {
      source = await showModalBottomSheet<ImageSource>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(tr('Take a photo')),
                onTap: () => Navigator.of(context).pop(ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(tr('Choose from gallery')),
                onTap: () => Navigator.of(context).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      );
    }
    if (source == null || !mounted) return;
    final XFile? file;
    try {
      file = await ref.read(imagePickerProvider).pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    } catch (_) {
      if (mounted) context.showSnack(tr("Couldn't open the camera or gallery."), error: true);
      return;
    }
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    final caption = await showDialog<String>(
      context: context,
      builder: (_) => PhotoPreviewDialog(bytes: bytes, initialCaption: _input.text.trim()),
    );
    if (caption == null || !mounted) return;
    await _runUpload(caption, () async {
      final ext = _extOf(file!.name);
      final subtype = switch (file.mimeType ?? ext) {
        'image/png' || 'png' => 'png',
        'image/webp' || 'webp' => 'webp',
        _ => 'jpeg',
      };
      final wanted = subtype == 'jpeg' ? 'jpg' : subtype;
      final filename = ext == wanted || (subtype == 'jpeg' && ext == 'jpeg') ? file.name : 'photo.$wanted';
      final path = await ref.read(chatRepositoryProvider).uploadPhoto(bytes, filename, subtype: subtype);
      return ChatAttachment(url: path, name: filename);
    });
  }

  Future<void> _pickVideo() async {
    final XFile? file;
    try {
      file = await ref.read(imagePickerProvider).pickVideo(source: ImageSource.gallery, maxDuration: const Duration(seconds: 120));
    } catch (_) {
      if (mounted) context.showSnack(tr("Couldn't open the gallery."), error: true);
      return;
    }
    if (file == null || !mounted) return;
    final mime = _videoMimes[_extOf(file.name)] ?? _videoMimes[_extOf(file.path)];
    if (mime == null) {
      context.showSnack(tr('Only MP4, WebM or MOV videos can be sent.'), error: true);
      return;
    }
    final size = await file.length();
    if (!mounted) return;
    if (size > _videoMaxBytes) {
      context.showSnack(tr('That video is too large (50 MB maximum).'), error: true);
      return;
    }
    await _confirmAndSendFile(
      kind: 'video',
      name: file.name.isEmpty ? 'video.${_extOf(file.path)}' : file.name,
      size: size,
      mime: mime,
      path: kIsWeb ? null : file.path,
      readBytes: file.readAsBytes,
    );
  }

  Future<void> _pickDocument() async {
    final PlatformFile? f;
    try {
      f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: _fileMimes.keys.toList());
    } catch (_) {
      if (mounted) context.showSnack(tr("Couldn't open the file picker."), error: true);
      return;
    }
    if (f == null || !mounted) return;
    final mime = _fileMimes[_extOf(f.name)];
    if (mime == null) {
      context.showSnack(tr("That file type can't be sent. Use PDF, Word, Excel, PowerPoint, TXT, CSV or ZIP."), error: true);
      return;
    }
    final size = await f.length() ?? 0;
    if (!mounted) return;
    if (size > _fileMaxBytes) {
      context.showSnack(tr('That file is too large (20 MB maximum).'), error: true);
      return;
    }
    await _confirmAndSendFile(kind: 'file', name: f.name, size: size, mime: mime, readBytes: f.readAsBytes);
  }

  Future<void> _confirmAndSendFile({
    required String kind,
    required String name,
    required int size,
    required String mime,
    required Future<Uint8List> Function() readBytes,
    String? path,
  }) async {
    final caption = await showDialog<String>(
      context: context,
      builder: (_) => FilePreviewDialog(kind: kind, name: name, size: size, initialCaption: _input.text.trim()),
    );
    if (caption == null || !mounted) return;
    await _runUpload(caption, () async {
      final bytes = path == null ? await readBytes() : null;
      return ref.read(chatRepositoryProvider).uploadChatFile(
            path: path,
            bytes: bytes,
            filename: name,
            mime: mime,
            onProgress: (sent, total) {
              if (mounted && total > 0) setState(() => _uploadProgress = sent / total);
            },
          );
    });
  }

  /// Uploads via [upload], then posts the message with that attachment.
  Future<void> _runUpload(String caption, Future<ChatAttachment> Function() upload) async {
    final reply = _replyTo;
    setState(() {
      _sending = true;
      _uploadProgress = 0;
    });
    try {
      final att = await upload();
      final m = await _socket.send(_repo, _id, caption, attachment: att, replyToId: reply?.id, mentionIds: _mentionIdsFor(caption));
      if (caption.isNotEmpty && _input.text.trim() == caption) _input.clear();
      _add(m);
      if (mounted) setState(() => _replyTo = null);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } catch (_) {
      if (mounted) context.showSnack(tr("Couldn't send the file — please try again."), error: true);
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _uploadProgress = null;
        });
      }
    }
  }

  // ── Message actions ──────────────────────────────────────────────────────

  Future<void> _showActions(CommunityChatMessage m, CommunityChatState state) async {
    if (m.isDeleted) return;
    final mine = m.senderId == _me;
    final scheme = Theme.of(context).colorScheme;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.reply_rounded), title: Text(tr('Reply')), onTap: () => Navigator.of(context).pop('reply')),
            if (m.text.isNotEmpty)
              ListTile(leading: const Icon(Icons.copy_rounded), title: Text(tr('Copy text')), onTap: () => Navigator.of(context).pop('copy')),
            if (mine && m.text.isNotEmpty)
              ListTile(leading: const Icon(Icons.edit_outlined), title: Text(tr('Edit')), onTap: () => Navigator.of(context).pop('edit')),
            if (mine || state.isModerator)
              ListTile(leading: const Icon(Icons.done_all_rounded), title: Text(tr('Seen by')), onTap: () => Navigator.of(context).pop('seen')),
            if (!mine)
              ListTile(leading: const Icon(Icons.flag_outlined), title: Text(tr('Report message')), onTap: () => Navigator.of(context).pop('report')),
            if (!mine && state.isModerator)
              ListTile(
                leading: Icon(Icons.person_off_outlined, color: scheme.error),
                title: Text(tr('Remove from chat'), style: TextStyle(color: scheme.error)),
                onTap: () => Navigator.of(context).pop('ban'),
              ),
            if (mine || state.isModerator)
              ListTile(
                leading: Icon(Icons.delete_outline, color: scheme.error),
                title: Text(tr('Delete'), style: TextStyle(color: scheme.error)),
                onTap: () => Navigator.of(context).pop('delete'),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'reply':
        setState(() => _replyTo = m);
        _focus.requestFocus();
      case 'copy':
        await Clipboard.setData(ClipboardData(text: m.text));
        if (mounted) context.showSnack(tr('Copied'));
      case 'edit':
        if (_editing == null) _draft = _input.text;
        setState(() {
          _editing = m;
          _replyTo = null;
        });
        _mentions
          ..clear()
          ..addAll(m.mentionNames);
        _input
          ..text = m.text
          ..selection = TextSelection.collapsed(offset: m.text.length);
        _focus.requestFocus();
      case 'seen':
        await _showSeen(m);
      case 'report':
        await _report(m);
      case 'ban':
        await _banSender(m);
      case 'delete':
        await _delete(m);
    }
  }

  Future<void> _showSeen(CommunityChatMessage m) async {
    List<CommunityChatMember> seen = const [];
    try {
      seen = await _repo.seenBy(_id, m.id);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(tr('Seen by'), style: Theme.of(context).textTheme.titleMedium),
              ),
              if (seen.isEmpty)
                Padding(padding: const EdgeInsets.all(20), child: Text(tr('Nobody has seen this yet.')))
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final s in seen)
                        ListTile(
                          leading: AppAvatar(name: s.name, imagePath: s.avatar, size: 36),
                          title: Text(s.name),
                          trailing: s.seenAt == null ? null : Text(DateFormat('HH:mm').format(s.seenAt!.toLocal())),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _report(CommunityChatMessage m) async {
    final reason = await showModalBottomSheet<ReelReportReason>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(tr('Report this message'), style: Theme.of(context).textTheme.titleMedium),
            ),
            for (final r in ReelReportReason.values.where((r) => r != ReelReportReason.copyright))
              ListTile(leading: const Icon(Icons.flag_outlined), title: Text(tr(r.label)), onTap: () => Navigator.of(context).pop(r)),
          ],
        ),
      ),
    );
    if (reason == null || !mounted) return;
    String? details;
    if (reason == ReelReportReason.other) {
      // The server requires a description for "Other".
      details = await showReasonDialog(context, title: tr('Tell us more'), confirmLabel: tr('Send report'), mustProvide: true);
      if (details == null || !mounted) return;
    }
    try {
      await _repo.reportMessage(m.id, reason.api, details: details);
      if (mounted) context.showSnack(tr('Report submitted — our team will review it'));
    } on ApiException catch (e) {
      // Already reported counts as done.
      if (mounted) context.showSnack(e.statusCode == 409 ? tr('Report submitted — our team will review it') : e.message, error: e.statusCode != 409);
    }
  }

  Future<void> _banSender(CommunityChatMessage m) async {
    final name = m.senderName ?? tr('this member');
    final ok = await confirmAction(
      context,
      title: tr('Remove from chat'),
      message: tr('Remove {name} from this chat? They stay in the community but can no longer read or send chat messages.')
          .replaceAll('{name}', name),
      confirmLabel: tr('Remove'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await _repo.banMember(_id, m.senderId);
      if (mounted) context.showSnack(tr('Member removed from the chat'));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _delete(CommunityChatMessage m) async {
    final ok = await confirmAction(
      context,
      title: tr('Delete this message?'),
      message: tr('It will be removed for everyone in this chat.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      _replace(await _repo.delete(_id, m.id));
      if (_editing?.id == m.id) _cancelEdit();
      if (_replyTo?.id == m.id) setState(() => _replyTo = null);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _toggleMute(CommunityChatState state) async {
    final next = !state.muted;
    try {
      await _repo.setMuted(_id, muted: next);
      ref.invalidate(communityChatStateProvider(_id));
      if (mounted) context.showSnack(next ? tr('Notifications muted for this chat') : tr('Notifications turned back on'));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _setEnabled({required bool enabled}) async {
    if (!enabled) {
      final ok = await confirmAction(
        context,
        title: tr('Turn chat off'),
        message: tr('Turn chat off for this community? Members will no longer be able to read or send messages.'),
        confirmLabel: tr('Turn off'),
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    try {
      await _repo.setChatEnabled(_id, enabled: enabled);
      ref.invalidate(communityChatStateProvider(_id));
      if (enabled) {
        _socket.join(_id);
        unawaited(_load(initial: true));
      }
      if (mounted) context.showSnack(enabled ? tr('Chat is now on') : tr('Chat is now off'));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  // ── UI ───────────────────────────────────────────────────────────────────

  /// Newest first (the list is reversed), with a day label above each day's oldest message.
  List<Object> _rows(List<CommunityChatMessage> messages) {
    final rows = <Object>[];
    DateTime? day;
    for (final m in messages) {
      final d = m.createdAt == null ? null : DateUtils.dateOnly(m.createdAt!.toLocal());
      if (d != null && d != day) {
        rows.add(d);
        day = d;
      }
      rows.add(m);
    }
    return rows.reversed.toList();
  }

  String? _typingLabel() {
    final names = _typingNames.values.toList();
    if (names.isEmpty) return null;
    if (names.length == 1) return tr('{name} is typing…').replaceAll('{name}', names.first);
    if (names.length == 2) {
      return tr('{a} and {b} are typing…').replaceAll('{a}', names[0]).replaceAll('{b}', names[1]);
    }
    return tr('Several people are typing…');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stateAsync = ref.watch(communityChatStateProvider(_id));
    final title = widget.title ?? tr('Community chat');
    final state = stateAsync.value;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const Icon(Icons.forum_outlined),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    _typingLabel() ?? (state?.muted == true ? tr('Notifications muted') : tr('Everyone in this community')),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: _typingNames.isNotEmpty ? AppColors.success : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (state != null && state.available)
            PopupMenuButton<String>(
              tooltip: tr('More'),
              onSelected: (v) => unawaited(v == 'mute' ? _toggleMute(state) : _setEnabled(enabled: false)),
              itemBuilder: (context) => [
                PopupMenuItem(value: 'mute', child: Text(state.muted ? tr('Unmute notifications') : tr('Mute notifications'))),
                if (state.isModerator) PopupMenuItem(value: 'off', child: Text(tr('Turn chat off'))),
              ],
            ),
        ],
      ),
      body: SafeArea(
        child: stateAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => InlineError(message: AsyncSection.errorMessage(e), onRetry: _refreshState),
          data: (s) => s.available ? _room(theme, s) : _unavailable(theme, s),
        ),
      ),
    );
  }

  Widget _unavailable(ThemeData theme, CommunityChatState s) {
    final disabled = s.reason == 'DISABLED';
    final banned = s.reason == 'BANNED';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.forum_outlined, size: 48, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              banned
                  ? tr('You were removed from this community chat.')
                  : disabled
                      ? (s.isModerator ? tr('The chat is off. You can turn it back on.') : tr('The community owner turned the group chat off.'))
                      : tr('Chat is not available for this community.'),
              textAlign: TextAlign.center,
            ),
            if (disabled && s.isModerator) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: () => unawaited(_setEnabled(enabled: true)), child: Text(tr('Turn chat on'))),
            ],
          ],
        ),
      ),
    );
  }

  Widget _room(ThemeData theme, CommunityChatState state) {
    final messages = _messages;
    return PopScope(
      canPop: !_emojiOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _emojiOpen = false);
      },
      child: Column(
        children: [
          Expanded(
            child: messages == null
                ? (_error != null
                    ? InlineError(message: AsyncSection.errorMessage(_error), onRetry: () => _load(initial: true))
                    : const Center(child: CircularProgressIndicator()))
                : messages.isEmpty
                    ? EmptyHint(message: tr('No messages yet. Say hello to the community!'), icon: Icons.waving_hand_outlined)
                    : Stack(
                        children: [
                          _list(messages, state),
                          if (_showJump)
                            Positioned(
                              right: 12,
                              bottom: 12,
                              child: Badge(
                                isLabelVisible: _unseen > 0,
                                label: Text('$_unseen'),
                                child: FloatingActionButton.small(
                                  heroTag: null,
                                  tooltip: tr('Jump to latest'),
                                  onPressed: _toBottom,
                                  child: const Icon(Icons.keyboard_arrow_down_rounded),
                                ),
                              ),
                            ),
                        ],
                      ),
          ),
          if (_editing != null) _banner(theme, Icons.edit_outlined, tr('Editing message'), _editing!.text, _cancelEdit),
          if (_replyTo != null)
            _banner(
              theme,
              Icons.reply_rounded,
              '${tr('Reply')} · ${_replyTo!.senderName ?? ''}',
              _replyTo!.text.isNotEmpty ? _replyTo!.text : _attachmentLabel(_replyTo!.attachment?.type),
              () => setState(() => _replyTo = null),
            ),
          if (_suggestions.isNotEmpty) _mentionList(theme),
          _composer(theme),
          if (_emojiOpen) EmojiPanel(onPick: _pickEmoji),
        ],
      ),
    );
  }

  static String _attachmentLabel(String? type) => switch (type) {
        'video' => tr('Video'),
        'file' => tr('Document'),
        'image' => tr('Photo'),
        _ => '',
      };

  Widget _list(List<CommunityChatMessage> messages, CommunityChatState state) {
    final rows = _rows(messages);
    final me = _me;
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      itemCount: rows.length + (_hasOlder ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == rows.length) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
        final row = rows[i];
        if (row is DateTime) return DayChip(label: chatDayLabel(row));
        final m = row as CommunityChatMessage;
        final above = i + 1 < rows.length ? rows[i + 1] : null;
        final grouped = above is CommunityChatMessage && above.senderId == m.senderId;
        return _GroupBubble(
          key: ValueKey(m.id),
          message: m,
          mine: m.senderId == me,
          me: me,
          grouped: grouped,
          onLongPress: () => _showActions(m, state),
          onSeen: () => _showSeen(m),
          refreshUrl: _repo.attachmentUrl,
        );
      },
    );
  }

  Widget _banner(ThemeData theme, IconData icon, String title, String body, VoidCallback onClose) => Container(
        color: theme.colorScheme.surfaceContainerHigh,
        padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
        child: Row(
          children: [
            Icon(icon, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                  Text(body, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            IconButton(tooltip: tr('Cancel'), onPressed: onClose, icon: const Icon(Icons.close)),
          ],
        ),
      );

  Widget _mentionList(ThemeData theme) => Material(
        color: theme.colorScheme.surfaceContainerHigh,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 200),
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [
              for (final m in _suggestions)
                ListTile(
                  dense: true,
                  leading: AppAvatar(name: m.name, imagePath: m.avatar, size: 28),
                  title: Text(m.name),
                  onTap: () => _pickMention(m),
                ),
            ],
          ),
        ),
      );

  Widget _composer(ThemeData theme) {
    final canSend = _input.text.trim().isNotEmpty && !_sending;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_uploadProgress != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: LinearProgressIndicator(value: _uploadProgress == 0 ? null : _uploadProgress),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (_editing == null)
                IconButton(
                  tooltip: tr('Attach'),
                  onPressed: _sending ? null : _showAttachSheet,
                  icon: const Icon(Icons.attach_file_rounded),
                ),
              Expanded(
                child: TextField(
                  controller: _input,
                  focusNode: _focus,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  onTap: () {
                    if (_emojiOpen) setState(() => _emojiOpen = false);
                  },
                  decoration: InputDecoration(
                    hintText: tr('Message the community'),
                    isDense: true,
                    counterText: '',
                    suffixIcon: IconButton(
                      tooltip: _emojiOpen ? tr('Show keyboard') : tr('Emoji'),
                      onPressed: _toggleEmoji,
                      icon: Icon(_emojiOpen ? Icons.keyboard_outlined : Icons.emoji_emotions_outlined),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: _editing != null ? tr('Save') : tr('Send'),
                onPressed: canSend ? _send : null,
                icon: _sending
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(_editing != null ? Icons.check_rounded : Icons.send_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One message of the group chat: sender name + avatar for others, a quoted
/// reply, highlighted @mentions, attachments, and "Seen by N" on your own.
class _GroupBubble extends ConsumerWidget {
  const _GroupBubble({
    super.key,
    required this.message,
    required this.mine,
    required this.me,
    required this.grouped,
    required this.onLongPress,
    required this.onSeen,
    required this.refreshUrl,
  });

  final CommunityChatMessage message;
  final bool mine, grouped;
  final String? me;
  final VoidCallback onLongPress, onSeen;
  final Future<String> Function(String messageId) refreshUrl;

  List<InlineSpan> _spans(String text, TextStyle base, Color accent) {
    final names = message.mentionNames.entries.where((e) => e.value.isNotEmpty).toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));
    if (names.isEmpty) return [TextSpan(text: text, style: base)];
    final re = RegExp(names.map((e) => RegExp.escape('@${e.value}')).join('|'));
    final spans = <InlineSpan>[];
    var last = 0;
    for (final match in re.allMatches(text)) {
      if (match.start > last) spans.add(TextSpan(text: text.substring(last, match.start), style: base));
      final me0 = names.firstWhere((e) => '@${e.value}' == match.group(0)).key == me;
      spans.add(TextSpan(
        text: match.group(0),
        style: base.copyWith(fontWeight: FontWeight.w700, color: accent, backgroundColor: me0 ? accent.withValues(alpha: 0.15) : null),
      ));
      last = match.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last), style: base));
    return spans;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final m = message;
    final fg = mine ? AppColors.stone900 : scheme.onSurface;
    final meta = mine ? AppColors.stone600 : scheme.onSurfaceVariant;
    final accent = mine ? AppColors.stone900 : scheme.primary;
    const r = Radius.circular(16);
    const tight = Radius.circular(4);
    final radius = BorderRadius.only(
      topLeft: !mine && grouped ? tight : r,
      topRight: mine && grouped ? tight : r,
      bottomLeft: r,
      bottomRight: r,
    );
    final hasMedia = !m.isDeleted && (m.attachment != null || m.sharedReel != null);
    final flushPhoto = !m.isDeleted && (m.attachment?.isImage ?? false);
    final base = TextStyle(color: fg, fontSize: 15, height: 1.3);
    final mentioned = !m.isDeleted && me != null && m.mentionIds.contains(me);

    final bubble = Material(
      color: mine ? AppColors.primaryLight : scheme.surfaceContainerHigh,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      shape: mentioned ? RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: scheme.primary, width: 1.5)) : null,
      child: InkWell(
        onLongPress: m.isDeleted ? null : onLongPress,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * (mine ? 0.78 : 0.7)),
          child: Padding(
            padding: flushPhoto ? EdgeInsets.zero : EdgeInsets.fromLTRB(hasMedia ? 4 : 12, hasMedia ? 4 : 8, hasMedia ? 4 : 12, 6),
            child: IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!mine && !grouped)
                    Padding(
                      padding: EdgeInsets.fromLTRB(flushPhoto ? 10 : 0, flushPhoto ? 6 : 0, 0, 2),
                      child: Text(
                        m.senderName ?? tr('Member'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: scheme.primary),
                      ),
                    ),
                  if (m.replyTo != null && !m.isDeleted) _quote(m.replyTo!, fg, scheme, padded: flushPhoto),
                  if (m.isDeleted)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.block, size: 15, color: meta),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            m.deletedByModerator ? tr('Message removed by a moderator') : tr('This message was deleted'),
                            style: TextStyle(fontStyle: FontStyle.italic, color: meta),
                          ),
                        ),
                      ],
                    )
                  else ...[
                    if (m.sharedReel != null) SharedReelBubble(card: m.sharedReel!, mine: mine),
                    if (m.attachment != null)
                      if (m.attachment!.isVideo)
                        VideoAttachment(attachment: m.attachment!, messageId: m.id, refreshUrl: refreshUrl)
                      else if (m.attachment!.isFile)
                        FileAttachment(attachment: m.attachment!, messageId: m.id, color: fg, refreshUrl: refreshUrl)
                      else
                        PhotoAttachment(attachment: m.attachment!),
                    if (m.text.isNotEmpty)
                      Padding(
                        padding: flushPhoto
                            ? const EdgeInsets.fromLTRB(10, 6, 10, 0)
                            : EdgeInsets.symmetric(horizontal: hasMedia ? 8 : 0, vertical: hasMedia ? 4 : 0),
                        child: Text.rich(TextSpan(children: _spans(m.text, base, accent))),
                      ),
                  ],
                  const SizedBox(height: 2),
                  Padding(
                    padding: flushPhoto ? const EdgeInsets.fromLTRB(10, 0, 10, 6) : EdgeInsets.symmetric(horizontal: hasMedia ? 6 : 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (m.editedAt != null && !m.isDeleted) ...[
                          Text(tr('edited'), style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: meta)),
                          const SizedBox(width: 4),
                        ],
                        if (m.createdAt != null)
                          Text(DateFormat('HH:mm').format(m.createdAt!.toLocal()), style: TextStyle(fontSize: 10, color: meta)),
                        if (mine && !m.isDeleted) ...[
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: onSeen,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  m.seenCount > 0 ? Icons.done_all : Icons.done,
                                  size: 14,
                                  color: m.seenCount > 0 ? const Color(0xFF34B7F1) : meta,
                                  semanticLabel: m.seenCount > 0 ? tr('Seen by {count}').replaceAll('{count}', '${m.seenCount}') : tr('Sent'),
                                ),
                                if (m.seenCount > 0) Text(' ${m.seenCount}', style: TextStyle(fontSize: 10, color: meta)),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(top: grouped ? 2 : 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!mine) ...[
              // Others' avatars sit beside the last bubble of a run, so keep the gutter for the rest.
              SizedBox(
                width: 30,
                child: grouped ? null : AppAvatar(name: m.senderName ?? '?', imagePath: m.senderAvatar, size: 28),
              ),
              const SizedBox(width: 6),
            ],
            Flexible(child: bubble),
          ],
        ),
      ),
    );
  }

  Widget _quote(CommunityChatReply r, Color fg, ColorScheme scheme, {required bool padded}) {
    final body = r.deleted
        ? tr('This message was deleted')
        : (r.text.isNotEmpty ? r.text : _CommunityChatScreenState._attachmentLabel(r.attachmentType));
    return Padding(
      padding: EdgeInsets.fromLTRB(padded ? 10 : 0, padded ? 6 : 0, padded ? 10 : 0, 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(6),
          border: Border(left: BorderSide(color: scheme.primary, width: 3)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.senderName ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
              Text(body, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: fg.withValues(alpha: 0.8))),
            ],
          ),
        ),
      ),
    );
  }
}
