import 'dart:async';
import 'dart:convert' show base64Decode;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';
import 'package:video_player/video_player.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/utils/launcher.dart';
import '../../../core/utils/media_url.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/network_image_box.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../community/presentation/screens/create_post_screen.dart' show imagePickerProvider;
import '../../reels/domain/reel.dart' show ReelReportReason;
import '../data/chat_repository.dart';
import '../data/chat_socket.dart';
import 'chat_providers.dart';
import 'emoji_panel.dart';

/// "Last seen 5m ago" / "Online" for a chat partner, or null when unknown.
String? presenceLabel({required bool online, DateTime? lastActiveAt}) {
  if (online) return tr('Online');
  if (lastActiveAt == null) return null;
  return tr('Last seen {time}').replaceAll('{time}', timeAgo(lastActiveAt));
}

/// Day label above a group of messages: Today, Yesterday, or the date.
String chatDayLabel(DateTime day, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final d = DateUtils.dateOnly(day);
  final diff = today.difference(d).inDays;
  if (diff == 0) return tr('Today');
  if (diff == 1) return tr('Yesterday');
  if (diff < 7) return DateFormat('EEEE').format(d);
  return d.year == today.year ? DateFormat('d MMMM').format(d) : DateFormat('d MMMM yyyy').format(d);
}

/// One conversation: live messages with sent / delivered / read ticks, photos,
/// shared reels, editing and deleting your own messages, older history on
/// scroll, the other person's online state and a typing hint.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.threadId, this.title});

  final String threadId;
  final String? title;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _subs = <StreamSubscription<Object?>>[];

  /// Oldest first.
  List<ChatMessage>? _messages;
  Object? _error;
  bool _hasOlder = false;
  bool _loadingOlder = false;
  bool _sending = false;
  bool _otherTyping = false;
  bool _showJump = false;
  bool _emojiOpen = false;
  int _unseen = 0;
  ChatMessage? _editing;
  /// What was typed before starting an edit, restored when the edit ends.
  String _draft = '';
  ChatConversation? _conv;
  Timer? _typingTimer;
  DateTime _lastTypingSent = DateTime.fromMillisecondsSinceEpoch(0);

  ChatRepository get _repo => ref.read(chatRepositoryProvider);
  ChatSocket get _socket => ref.read(chatSocketProvider);
  String? get _me => ref.read(currentUserProvider)?.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // A leftover snack would sit on top of the message box.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    });
    _scroll.addListener(_onScroll);
    _input.addListener(() => setState(() {}));
    unawaited(_load(initial: true));
    unawaited(_loadConversation());

    final socket = _socket;
    _subs.addAll([
      socket.messages.listen(_onMessage),
      socket.updates.listen((m) {
        if (m.conversationId == widget.threadId) _replace(m);
      }),
      socket.reads.listen((r) {
        if (r.conversationId != widget.threadId || r.readerId == _me) return;
        // Only messages that existed when the reader caught up are read; later ones are still unread.
        final readAt = r.readAt;
        _mapMine(
          (m) => m.readAt == null && (readAt == null || (m.createdAt != null && !m.createdAt!.isAfter(readAt)))
              ? m.copyWith(readAt: readAt ?? DateTime.now(), deliveredAt: m.deliveredAt ?? readAt)
              : m,
        );
      }),
      socket.deliveries.listen((d) {
        if (d.conversationId != widget.threadId) return;
        _mapMine((m) => m.deliveredAt == null ? m.copyWith(deliveredAt: d.deliveredAt ?? DateTime.now()) : m);
      }),
      socket.typing.listen((t) {
        if (t.conversationId != widget.threadId || t.userId == _me) return;
        _typingTimer?.cancel();
        setState(() => _otherTyping = t.typing);
        // A lost "stopped typing" event must not leave the hint stuck.
        if (t.typing) {
          _typingTimer = Timer(const Duration(seconds: 5), () => mounted ? setState(() => _otherTyping = false) : null);
        }
      }),
      socket.presence.listen((p) {
        final conv = _conv;
        if (conv == null || p.userId != conv.otherUserId || !mounted) return;
        setState(() => _conv = conv.copyWith(online: p.online, lastActiveAt: p.lastActiveAt));
        if (!p.online) setState(() => _otherTyping = false);
      }),
      // Anything missed while offline.
      socket.connections.listen((_) => unawaited(_load())),
      // The other member accepted / declined, or a reply re-opened the chat: pick up the new request state.
      socket.requests.listen((_) => unawaited(_loadConversation())),
    ]);
  }

  /// Back from the background: the socket may have dropped meanwhile, so catch up and mark what's visible as read.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTyping();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _typingTimer?.cancel();
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ── Loading ──────────────────────────────────────────────────────────────

  Future<void> _load({bool initial = false}) async {
    try {
      final msgs = await _repo.messages(widget.threadId);
      if (!mounted) return;
      setState(() {
        // Keep older pages already loaded; the newest page replaces its own range.
        final older = (_messages ?? const <ChatMessage>[]).where((m) => !msgs.any((x) => x.id == m.id));
        final first = msgs.isEmpty ? null : msgs.first.createdAt;
        _messages = [
          ...older.where((m) => first == null || (m.createdAt != null && m.createdAt!.isBefore(first))),
          ...msgs,
        ];
        if (initial) _hasOlder = msgs.length >= chatPageSize;
        _error = null;
      });
      _socket.markRead(widget.threadId);
    } catch (e) {
      if (mounted && initial) setState(() => _error = e);
    }
  }

  Future<void> _loadOlder() async {
    final list = _messages;
    final oldest = list?.firstOrNull?.createdAt;
    if (_loadingOlder || !_hasOlder || list == null || oldest == null) return;
    setState(() => _loadingOlder = true);
    try {
      final page = await _repo.messages(widget.threadId, beforeId: list.first.id);
      if (!mounted) return;
      setState(() {
        final known = list.map((m) => m.id).toSet();
        _messages = [...page.where((m) => !known.contains(m.id)), ...list];
        _hasOlder = page.length >= chatPageSize;
      });
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  /// Name, photo and online state of the other person (also for chats opened
  /// from a notification, which arrive without a name).
  Future<void> _loadConversation() async {
    final fromInbox = ref.read(chatConversationsProvider).value?.where((c) => c.id == widget.threadId).firstOrNull;
    if (fromInbox != null) setState(() => _conv = fromInbox);
    try {
      final conv = await _repo.conversation(widget.threadId);
      if (mounted) setState(() => _conv = conv);
    } catch (_) {
      // The header falls back to the name passed in; nothing else depends on it.
    }
  }

  // ── Live updates ─────────────────────────────────────────────────────────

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

  void _mapMine(ChatMessage Function(ChatMessage) f) {
    final list = _messages;
    if (list == null || !mounted) return;
    final me = _me;
    setState(() => _messages = [for (final m in list) m.senderId == me ? f(m) : m]);
  }

  void _replace(ChatMessage m) {
    final list = _messages;
    if (list == null || !mounted) return;
    setState(() => _messages = [for (final x in list) x.id == m.id ? m : x]);
  }

  void _onMessage(ChatMessage m) {
    if (m.conversationId != widget.threadId || !mounted) return;
    final mine = m.senderId == _me;
    _add(m, scroll: mine || _nearBottom);
    if (!mine) {
      _socket.markRead(widget.threadId);
      setState(() => _otherTyping = false);
    }
  }

  void _add(ChatMessage m, {bool scroll = true}) {
    final list = _messages ?? const <ChatMessage>[];
    if (list.any((x) => x.id == m.id)) return;
    setState(() {
      _messages = [...list, m];
      if (!scroll) _unseen++;
    });
    if (scroll) _toBottom();
  }

  void _toBottom({bool animate = true}) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    if (animate) {
      unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut));
    } else {
      _scroll.jumpTo(0);
    }
  });

  // ── Sending ──────────────────────────────────────────────────────────────

  void _onChanged(String value) {
    if (_editing != null) return;
    final now = DateTime.now();
    if (value.isNotEmpty && now.difference(_lastTypingSent) > const Duration(milliseconds: 2500)) {
      _lastTypingSent = now;
      _socket.setTyping(widget.threadId, typing: true);
    } else if (value.isEmpty) {
      _stopTyping();
    }
  }

  /// Tells the other side we stopped typing (box cleared, message sent, or leaving the thread).
  void _stopTyping() {
    if (_lastTypingSent.millisecondsSinceEpoch == 0) return;
    _lastTypingSent = DateTime.fromMillisecondsSinceEpoch(0);
    _socket.setTyping(widget.threadId, typing: false);
  }

  /// 0..1 while a video/document uploads (null otherwise).
  double? _uploadProgress;

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    final editing = _editing;
    setState(() => _sending = true);
    try {
      if (editing != null) {
        if (text != editing.text) _replace(await _repo.edit(widget.threadId, editing.id, text));
        _cancelEdit();
      } else {
        final m = await _socket.send(widget.threadId, text);
        _input.clear();
        _add(m);
        _stopTyping();
      }
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } catch (_) {
      if (mounted) context.showSnack(tr("Couldn't send your message — please try again."), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Paperclip: photo, video or document.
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

  static String _extOf(String name) => name.contains('.') ? name.split('.').last.toLowerCase() : '';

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
      builder: (_) => _FilePreviewDialog(kind: kind, name: name, size: size, initialCaption: _input.text.trim()),
    );
    if (caption == null || !mounted) return;
    setState(() {
      _sending = true;
      _uploadProgress = 0;
    });
    try {
      final bytes = path == null ? await readBytes() : null;
      final att = await _repo.uploadChatFile(
        path: path,
        bytes: bytes,
        filename: name,
        mime: mime,
        onProgress: (sent, total) {
          if (mounted && total > 0) setState(() => _uploadProgress = sent / total);
        },
      );
      final m = await _socket.send(widget.threadId, caption, attachment: att);
      if (caption.isNotEmpty && _input.text.trim() == caption) _input.clear();
      _add(m);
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
      builder: (_) => _PhotoPreviewDialog(bytes: bytes, initialCaption: _input.text.trim()),
    );
    if (caption == null || !mounted) return;
    await _sendPhoto(bytes, file.name, file.mimeType, caption);
  }

  Future<void> _sendPhoto(Uint8List bytes, String name, String? mimeType, String caption) async {
    setState(() => _sending = true);
    try {
      final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
      // The upload accepts JPEG, PNG and WebP; the picker re-encodes others to JPEG.
      final subtype = switch (mimeType ?? ext) {
        'image/png' || 'png' => 'png',
        'image/webp' || 'webp' => 'webp',
        _ => 'jpeg',
      };
      final wanted = subtype == 'jpeg' ? 'jpg' : subtype;
      final keepName = ext == wanted || (subtype == 'jpeg' && ext == 'jpeg');
      final filename = keepName ? name : 'photo.$wanted';
      final path = await _repo.uploadPhoto(bytes, filename, subtype: subtype);
      final m = await _socket.send(
        widget.threadId,
        caption,
        attachment: ChatAttachment(url: path, name: filename),
      );
      if (caption.isNotEmpty && _input.text.trim() == caption) _input.clear();
      _add(m);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } catch (_) {
      if (mounted) context.showSnack(tr("Couldn't send the photo — please try again."), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ── Message actions ──────────────────────────────────────────────────────

  Future<void> _showActions(ChatMessage m) async {
    if (m.isDeleted) return;
    final mine = m.senderId == _me;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (m.text.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: Text(tr('Copy text')),
                onTap: () => Navigator.of(context).pop('copy'),
              ),
            if (mine && m.text.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(tr('Edit')),
                onTap: () => Navigator.of(context).pop('edit'),
              ),
            if (!mine)
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: Text(tr('Report message')),
                onTap: () => Navigator.of(context).pop('report'),
              ),
            if (mine)
              ListTile(
                leading: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                title: Text(tr('Delete'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
                onTap: () => Navigator.of(context).pop('delete'),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: m.text));
        if (mounted) context.showSnack(tr('Copied'));
      case 'edit':
        if (_editing == null) _draft = _input.text;
        setState(() => _editing = m);
        _input
          ..text = m.text
          ..selection = TextSelection.collapsed(offset: m.text.length);
        _focus.requestFocus();
      case 'delete':
        await _delete(m);
      case 'report':
        await _report(m);
    }
  }

  Future<void> _report(ChatMessage m) async {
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
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: Text(tr(r.label)),
                onTap: () => Navigator.of(context).pop(r),
              ),
          ],
        ),
      ),
    );
    if (reason == null || !mounted) return;
    String? details;
    if (reason == ReelReportReason.other) {
      details = await showReasonDialog(context, title: tr('Tell us more'), confirmLabel: tr('Send report'));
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

  Future<void> _toggleMute() async {
    final conv = _conv;
    if (conv == null) return;
    final next = !conv.muted;
    try {
      await _repo.setMuted(widget.threadId, muted: next);
      if (!mounted) return;
      setState(() => _conv = conv.copyWith(muted: next));
      ref.invalidate(chatConversationsProvider);
      context.showSnack(next ? tr('Notifications muted for this chat') : tr('Notifications turned back on'));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _answerRequest({required bool accept}) async {
    try {
      if (accept) {
        await _repo.acceptRequest(widget.threadId);
        if (mounted) setState(() => _conv = _conv?.copyWith(requestStatus: 'ACCEPTED'));
      } else {
        await _repo.declineRequest(widget.threadId);
      }
      ref
        ..invalidate(chatConversationsProvider)
        ..invalidate(chatRequestsProvider)
        ..invalidate(chatRequestCountProvider)
        ..invalidate(chatUnreadProvider);
      if (!accept && mounted) context.pop();
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _blockMember() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Block this member?')),
        content: Text(tr('They will no longer be able to message you.')),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(tr('Block'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _repo.blockFromChat(widget.threadId);
      ref
        ..invalidate(chatConversationsProvider)
        ..invalidate(chatRequestsProvider)
        ..invalidate(chatRequestCountProvider)
        ..invalidate(chatUnreadProvider);
      if (mounted) {
        context.showSnack(tr('Member blocked'));
        context.pop();
      }
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _hideConversation() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Delete this conversation?')),
        content: Text(tr('It is removed for you only, and comes back if they message you again.')),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(tr('Delete'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _repo.hideConversation(widget.threadId);
      ref
        ..invalidate(chatConversationsProvider)
        ..invalidate(chatUnreadProvider);
      if (mounted) context.pop();
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _delete(ChatMessage m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Delete this message?')),
        content: Text(tr('It will be removed for both of you.')),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(tr('Delete'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      _replace(await _repo.delete(widget.threadId, m.id));
      if (_editing?.id == m.id) _cancelEdit();
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  /// Shows the emoji panel in place of the keyboard, or back again.
  void _toggleEmoji() {
    if (_emojiOpen) {
      setState(() => _emojiOpen = false);
      _focus.requestFocus();
    } else {
      _focus.unfocus();
      setState(() => _emojiOpen = true);
    }
  }

  void _pickEmoji(String emoji) {
    if (!insertEmoji(_input, emoji, maxLength: 2000)) return; // server limit, in UTF-16 units
    _onChanged(_input.text);
  }

  void _cancelEdit() {
    setState(() => _editing = null);
    // Give back whatever was being typed before the edit started instead of wiping it.
    _input.value = TextEditingValue(text: _draft, selection: TextSelection.collapsed(offset: _draft.length));
    _draft = '';
  }

  void _openProfile() {
    final id = _conv?.otherUserId;
    if (id == null) return;
    // Member profiles live outside the console, so the router would bounce an
    // admin straight back to the dashboard mid-conversation. The web keeps
    // these links inert for admins too (profile-link.directive.ts).
    if (ref.read(currentUserProvider)?.isAdmin ?? false) return;
    unawaited(context.push(AppRoutes.memberProfile(id)));
  }

  // ── UI ───────────────────────────────────────────────────────────────────

  /// Newest first (the list is reversed), with a day label after each day's
  /// oldest message so it shows above that day.
  List<Object> _rows(List<ChatMessage> messages) {
    final rows = <Object>[];
    DateTime? day;
    for (final m in messages) {
      final d = m.createdAt == null ? null : DateUtils.dateOnly(m.createdAt!);
      if (d != null && d != day) {
        rows.add(d);
        day = d;
      }
      rows.add(m);
    }
    return rows.reversed.toList();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider)?.id;
    final theme = Theme.of(context);
    final messages = _messages;
    final conv = _conv;
    final name = widget.title ?? conv?.otherName ?? tr('Chat');
    final status = _otherTyping
        ? tr('typing…')
        : (conv == null ? null : presenceLabel(online: conv.online, lastActiveAt: conv.lastActiveAt));

    return PopScope(
      // Back closes the emoji panel first, like the keyboard.
      canPop: !_emojiOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _emojiOpen = false);
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: InkWell(
            onTap: conv == null ? null : _openProfile,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              child: Row(
                children: [
                  PresenceAvatar(name: name, imagePath: conv?.otherAvatar, online: conv?.online ?? false, size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (status != null)
                          Text(
                            status,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: _otherTyping || (conv?.online ?? false)
                                  ? AppColors.success
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            PopupMenuButton<String>(
              tooltip: tr('More'),
              onSelected: (v) => unawaited(switch (v) {
                'mute' => _toggleMute(),
                'block' => _blockMember(),
                _ => _hideConversation(),
              }),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'mute',
                  child: Text(conv?.muted == true ? tr('Unmute notifications') : tr('Mute notifications')),
                ),
                PopupMenuItem(value: 'block', child: Text(tr('Block member'))),
                PopupMenuItem(value: 'hide', child: Text(tr('Delete conversation'))),
              ],
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: messages == null
                    ? (_error != null
                          ? InlineError(message: AsyncSection.errorMessage(_error), onRetry: () => _load(initial: true))
                          : const Center(child: CircularProgressIndicator()))
                    : messages.isEmpty
                    ? EmptyHint(message: tr('Say hello 👋'), icon: Icons.waving_hand_outlined)
                    : Stack(
                        children: [
                          _messageList(messages, me),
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
                                  onPressed: () => _toBottom(),
                                  child: const Icon(Icons.keyboard_arrow_down_rounded),
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
              if (_editing != null) _editBanner(theme),
              if (conv?.isIncomingRequest ?? false) _requestBanner(theme, conv!),
              _composer(theme),
              if (_emojiOpen) EmojiPanel(onPick: _pickEmoji),
            ],
          ),
        ),
      ),
    );
  }

  Widget _messageList(List<ChatMessage> messages, String? me) {
    final rows = _rows(messages);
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
        if (row is DateTime) return _DayChip(label: chatDayLabel(row));
        final m = row as ChatMessage;
        // rows are newest first: the visually-previous message is at i + 1.
        final above = i + 1 < rows.length ? rows[i + 1] : null;
        final grouped = above is ChatMessage && above.senderId == m.senderId;
        return _MessageBubble(message: m, mine: m.senderId == me, grouped: grouped, onLongPress: () => _showActions(m));
      },
    );
  }

  Widget _editBanner(ThemeData theme) => Container(
    color: theme.colorScheme.surfaceContainerHigh,
    padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
    child: Row(
      children: [
        Icon(Icons.edit_outlined, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Editing message'), style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text(_editing!.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        IconButton(tooltip: tr('Cancel editing'), onPressed: _cancelEdit, icon: const Icon(Icons.close)),
      ],
    ),
  );

  /// Accept / Decline / Block for a message request someone sent me.
  Widget _requestBanner(ThemeData theme, ChatConversation conv) => Container(
    color: theme.colorScheme.surfaceContainerHigh,
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${conv.otherName} ${tr('wants to send you a message. They will not know you have seen it until you reply.')}',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          FilledButton(onPressed: () => unawaited(_answerRequest(accept: true)), child: Text(tr('Accept'))),
          OutlinedButton(onPressed: () => unawaited(_answerRequest(accept: false)), child: Text(tr('Decline'))),
          TextButton(onPressed: () => unawaited(_blockMember()), child: Text(tr('Block'))),
        ]),
      ],
    ),
  );

  Widget _lockedNote(ThemeData theme, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
    ),
  );

  Widget _composer(ThemeData theme) {
    if (_conv?.otherChatAllowed == false) {
      return _lockedNote(theme, tr("This member isn't accepting messages"));
    }
    final conv = _conv;
    if (conv != null && conv.isDeclinedByThem) {
      return _lockedNote(theme, tr("This member isn't accepting messages from you."));
    }
    // A request allows one plain text message; after that the sender waits for the recipient.
    final sentOne = (_messages ?? const <ChatMessage>[]).any((m) => m.senderId == _me && m.deletedAt == null);
    if (conv != null && conv.isPendingOutgoing && sentOne) {
      return _lockedNote(theme, tr('Your message request was sent. You can chat further once they accept.'));
    }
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
          if (_editing == null && !(conv?.isPendingOutgoing ?? false))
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
              textInputAction: TextInputAction.send,
              onChanged: _onChanged,
              onSubmitted: (_) => _send(),
              onTap: () {
                if (_emojiOpen) setState(() => _emojiOpen = false);
              },
              decoration: InputDecoration(
                hintText: tr('Message'),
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

/// Avatar with a green "online" dot. Used by the inbox and the chat header.
class PresenceAvatar extends StatelessWidget {
  const PresenceAvatar({super.key, required this.name, this.imagePath, required this.online, this.size = 40});

  final String name;
  final String? imagePath;
  final bool online;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dot = (size * 0.3).clamp(9.0, 14.0);
    return Semantics(
      label: online ? tr('Online') : null,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AppAvatar(name: name, imagePath: imagePath, size: size),
            if (online)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                    border: Border.all(color: Theme.of(context).colorScheme.surface, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.label});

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

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.mine, required this.grouped, required this.onLongPress});

  final ChatMessage message;
  final bool mine, grouped;
  final VoidCallback onLongPress;

  static Widget ticks(MessageStatus status, Color base) {
    final read = status == MessageStatus.read;
    return Icon(
      status == MessageStatus.sent ? Icons.done : Icons.done_all,
      size: 14,
      color: read ? const Color(0xFF34B7F1) : base,
      semanticLabel: switch (status) {
        MessageStatus.sent => tr('Sent'),
        MessageStatus.delivered => tr('Delivered'),
        MessageStatus.read => tr('Read'),
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final m = message;
    final fg = mine ? AppColors.stone900 : scheme.onSurface;
    final meta = mine ? AppColors.stone600 : scheme.onSurfaceVariant;
    const r = Radius.circular(16);
    const tight = Radius.circular(4);
    final radius = BorderRadius.only(
      topLeft: !mine && grouped ? tight : r,
      topRight: mine && grouped ? tight : r,
      bottomLeft: r,
      bottomRight: r,
    );
    final hasMedia = !m.isDeleted && (m.attachment != null || m.sharedReel != null);
    // A photo fills the bubble completely — no tinted frame around it. The
    // shared-reel card keeps its small inset: it is a card in its own right,
    // with its own corner rounding that reads wrong flush against the edge.
    final flushPhoto = !m.isDeleted && (m.attachment?.isImage ?? false);

    final footer = Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (m.editedAt != null && !m.isDeleted) ...[
          Text(
            tr('edited'),
            style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: meta),
          ),
          const SizedBox(width: 4),
        ],
        if (m.createdAt != null)
          Text(DateFormat('HH:mm').format(m.createdAt!), style: TextStyle(fontSize: 10, color: meta)),
        if (mine && !m.isDeleted) ...[const SizedBox(width: 4), ticks(m.status, meta)],
      ],
    );

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(top: grouped ? 2 : 8),
        child: Material(
          color: mine ? AppColors.primaryLight : scheme.surfaceContainerHigh,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onLongPress: m.isDeleted ? null : onLongPress,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
              child: Padding(
                // A photo goes edge to edge, so the caption and timestamp below
                // it carry their own insets instead (see below).
                padding: flushPhoto
                    ? EdgeInsets.zero
                    : EdgeInsets.fromLTRB(hasMedia ? 4 : 12, hasMedia ? 4 : 8, hasMedia ? 4 : 12, 6),
                // Intrinsic width + stretch: text starts at the left while the
                // time sits at the right edge of the widest line.
                child: IntrinsicWidth(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (m.isDeleted)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.block, size: 15, color: meta),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                tr('This message was deleted'),
                                style: TextStyle(fontStyle: FontStyle.italic, color: meta),
                              ),
                            ),
                          ],
                        )
                      else ...[
                        if (m.sharedReel != null) SharedReelBubble(card: m.sharedReel!, mine: mine),
                        if (m.attachment != null)
                          if (m.attachment!.isVideo)
                            _VideoAttachment(attachment: m.attachment!, messageId: m.id)
                          else if (m.attachment!.isFile)
                            _FileAttachment(attachment: m.attachment!, messageId: m.id, color: fg)
                          else
                            _PhotoAttachment(attachment: m.attachment!),
                        if (m.text.isNotEmpty)
                          Padding(
                            padding: flushPhoto
                                ? const EdgeInsets.fromLTRB(10, 6, 10, 0)
                                : EdgeInsets.symmetric(horizontal: hasMedia ? 8 : 0, vertical: hasMedia ? 4 : 0),
                            child: Text(m.text, style: TextStyle(color: fg, fontSize: 15, height: 1.3)),
                          ),
                      ],
                      const SizedBox(height: 2),
                      Padding(
                        padding: flushPhoto
                            ? const EdgeInsets.fromLTRB(10, 0, 10, 6)
                            : EdgeInsets.symmetric(horizontal: hasMedia ? 6 : 0),
                        child: footer,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoAttachment extends StatelessWidget {
  const _PhotoAttachment({required this.attachment});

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

final _thumbCache = <String, Uint8List>{};

/// Decodes a `data:image/...;base64,` preview once and keeps it, since bubbles rebuild often.
Uint8List? _thumbBytes(String? dataUri) {
  if (dataUri == null) return null;
  final comma = dataUri.indexOf(',');
  if (comma < 0) return null;
  try {
    return _thumbCache.putIfAbsent(dataUri, () => base64Decode(dataUri.substring(comma + 1)));
  } on FormatException {
    return null;
  }
}

/// A video in a chat: a poster tile that opens the player.
class _VideoAttachment extends ConsumerWidget {
  const _VideoAttachment({required this.attachment, required this.messageId});

  final ChatAttachment attachment;
  final String messageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    button: true,
    label: tr('Video. Tap to play.'),
    child: GestureDetector(
      onTap: () async {
        // The link in the message expires after a few hours: ask for a fresh one each time it is opened.
        final path = await ref.read(chatRepositoryProvider).attachmentUrl(messageId).catchError((Object _) => attachment.url);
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
            if (_thumbBytes(attachment.thumbnail) case final bytes?)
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
class _FileAttachment extends ConsumerWidget {
  const _FileAttachment({required this.attachment, required this.messageId, required this.color});

  final ChatAttachment attachment;
  final String messageId;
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
          final path = await ref.read(chatRepositoryProvider).attachmentUrl(messageId).catchError((Object _) => attachment.url);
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
class _FilePreviewDialog extends StatefulWidget {
  const _FilePreviewDialog({required this.kind, required this.name, required this.size, required this.initialCaption});

  final String kind, name, initialCaption;
  final int size;

  @override
  State<_FilePreviewDialog> createState() => _FilePreviewDialogState();
}

class _FilePreviewDialogState extends State<_FilePreviewDialog> {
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
class _PhotoPreviewDialog extends StatefulWidget {
  const _PhotoPreviewDialog({required this.bytes, required this.initialCaption});

  final Uint8List bytes;
  final String initialCaption;

  @override
  State<_PhotoPreviewDialog> createState() => _PhotoPreviewDialogState();
}

class _PhotoPreviewDialogState extends State<_PhotoPreviewDialog> {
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

/// A reel sent in a chat: its cover, author and caption; tap opens the player.
class SharedReelBubble extends StatelessWidget {
  const SharedReelBubble({super.key, required this.card, required this.mine});

  final SharedReelCard card;
  final bool mine;

  static String _time(int ms) {
    final s = (ms / 1000).round();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final text = mine ? AppColors.stone900 : null;
    if (!card.available) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.movie_outlined, size: 16, color: text),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                tr('This reel is no longer available'),
                style: TextStyle(fontStyle: FontStyle.italic, color: text),
              ),
            ),
          ],
        ),
      );
    }
    return Semantics(
      button: true,
      label: tr('Open reel'),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push(AppRoutes.reelDetail(card.id)),
        child: SizedBox(
          width: 180,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 9 / 14,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: AppColors.stone900),
                      if (card.coverUrl != null)
                        NetworkImageBox(path: card.coverUrl, fallbackIcon: Icons.movie_outlined),
                      const Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: Color(0x73000000), shape: BoxShape.circle),
                          child: Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 30),
                          ),
                        ),
                      ),
                      if (card.durationMs != null)
                        Positioned(
                          right: 6,
                          bottom: 6,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0x8C000000),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              child: Text(
                                _time(card.durationMs!),
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                child: Row(
                  children: [
                    Icon(Icons.movie_outlined, size: 14, color: text),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        card.authorName ?? tr('Reel'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: text),
                      ),
                    ),
                  ],
                ),
              ),
              if ((card.caption ?? '').trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    card.caption!.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: text),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
