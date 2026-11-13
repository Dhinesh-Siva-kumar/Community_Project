import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../data/chat_repository.dart';
import '../data/chat_socket.dart';
import 'chat_providers.dart';

/// The Messages page: every conversation, newest first.
class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Messages'))),
        body: const SafeArea(child: ChatInboxList()),
      );
}

/// One row per conversation, newest first. Updates live. Used by the
/// Messages page and the Student Connect Chats tab.
class ChatInboxList extends ConsumerWidget {
  const ChatInboxList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final threads = ref.watch(chatConversationsProvider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(chatConversationsProvider.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          AsyncSection<List<ChatConversation>>(
            value: threads,
            onRetry: () => ref.invalidate(chatConversationsProvider),
            data: (items) => items.isEmpty
                ? EmptyHint(
                    message: tr('No conversations yet. Open a member\'s profile and tap Message to start one.'),
                    icon: Icons.chat_bubble_outline,
                  )
                : Column(children: [
                    for (final t in items)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: AppAvatar(name: t.otherName, imagePath: t.otherAvatar),
                          title: Text(t.otherName, style: TextStyle(fontWeight: t.unread > 0 ? FontWeight.w700 : null)),
                          subtitle: Text(t.lastMessage ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (t.lastMessageAt != null) Text(timeAgo(t.lastMessageAt!), style: const TextStyle(fontSize: 11)),
                              if (t.unread > 0) Badge(label: Text(tr('${t.unread}'))),
                            ],
                          ),
                          onTap: () async {
                            await context.push(AppRoutes.messageThread(t.id), extra: t.otherName);
                            ref.invalidate(chatConversationsProvider);
                          },
                        ),
                      ),
                  ]),
          ),
        ],
      ),
    );
  }
}

/// One conversation: messages arrive over the chat socket, with sent /
/// delivered / read ticks on the user's own messages and a typing hint.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.threadId, this.title});

  final String threadId;
  final String? title;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _subs = <StreamSubscription<Object?>>[];
  List<ChatMessage>? _messages;
  Object? _error;
  bool _sending = false;
  bool _otherTyping = false;
  Timer? _typingTimer;
  DateTime _lastTypingSent = DateTime.fromMillisecondsSinceEpoch(0);

  ChatRepository get _repo => ref.read(chatRepositoryProvider);
  ChatSocket get _socket => ref.read(chatSocketProvider);
  String? get _me => ref.read(currentUserProvider)?.id;

  @override
  void initState() {
    super.initState();
    // A leftover snack would sit on top of the message box.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    });
    unawaited(_load(initial: true));

    final socket = _socket;
    _subs.addAll([
      socket.messages.listen(_onMessage),
      socket.reads.listen((r) {
        if (r.conversationId != widget.threadId || r.readerId == _me) return;
        _mapMine((m) => m.readAt == null ? m.copyWith(readAt: r.readAt ?? DateTime.now(), deliveredAt: m.deliveredAt ?? r.readAt) : m);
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
        if (t.typing) _typingTimer = Timer(const Duration(seconds: 5), () => mounted ? setState(() => _otherTyping = false) : null);
      }),
      // Anything missed while offline.
      socket.connections.listen((_) => unawaited(_load())),
    ]);
  }

  @override
  void dispose() {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _typingTimer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _mapMine(ChatMessage Function(ChatMessage) f) {
    final list = _messages;
    if (list == null || !mounted) return;
    final me = _me;
    setState(() => _messages = [for (final m in list) m.senderId == me ? f(m) : m]);
  }

  void _onMessage(ChatMessage m) {
    if (m.conversationId != widget.threadId || !mounted) return;
    _add(m);
    if (m.senderId != _me) _socket.markRead(widget.threadId);
  }

  void _add(ChatMessage m) {
    final list = _messages ?? const <ChatMessage>[];
    if (list.any((x) => x.id == m.id)) return;
    setState(() => _messages = [...list, m]);
    _toBottom();
  }

  Future<void> _load({bool initial = false}) async {
    try {
      final msgs = await _repo.messages(widget.threadId);
      if (!mounted) return;
      setState(() {
        _messages = msgs;
        _error = null;
      });
      _socket.markRead(widget.threadId);
      _toBottom();
    } catch (e) {
      if (mounted && initial) setState(() => _error = e);
    }
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });

  void _onChanged(String value) {
    final now = DateTime.now();
    if (value.isNotEmpty && now.difference(_lastTypingSent) > const Duration(milliseconds: 2500)) {
      _lastTypingSent = now;
      _socket.setTyping(widget.threadId, typing: true);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final m = await _socket.send(widget.threadId, text);
      _input.clear();
      _add(m);
      _socket.setTyping(widget.threadId, typing: false);
      _lastTypingSent = DateTime.fromMillisecondsSinceEpoch(0);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } catch (_) {
      if (mounted) context.showSnack(tr("Couldn't send your message — please try again."), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Opened without a name (push tap, deep link): look it up in the inbox.
  String? _titleFromInbox() => ref
      .watch(chatConversationsProvider)
      .value
      ?.where((c) => c.id == widget.threadId)
      .map((c) => c.otherName)
      .firstOrNull;

  static Widget _ticks(MessageStatus status, Color base) {
    final read = status == MessageStatus.read;
    return Icon(
      status == MessageStatus.sent ? Icons.done : Icons.done_all,
      size: 14,
      color: read ? const Color(0xFF34B7F1) : base,
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider)?.id;
    final scheme = Theme.of(context).colorScheme;
    final messages = _messages;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title ?? _titleFromInbox() ?? tr('Chat')),
            if (_otherTyping) Text(tr('typing…'), style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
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
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.all(12),
                          itemCount: messages.length,
                          itemBuilder: (_, i) {
                            final m = messages[i];
                            final mine = m.senderId == me;
                            final meta = mine ? AppColors.stone600 : scheme.onSurfaceVariant;
                            return Align(
                              alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.symmetric(vertical: 3),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
                                decoration: BoxDecoration(
                                  color: mine ? AppColors.primaryLight : scheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(m.text, style: TextStyle(color: mine ? AppColors.stone900 : null)),
                                    Row(mainAxisSize: MainAxisSize.min, children: [
                                      if (m.createdAt != null)
                                        Text(DateFormat('d MMM, HH:mm').format(m.createdAt!), style: TextStyle(fontSize: 10, color: meta)),
                                      if (mine) ...[const SizedBox(width: 4), _ticks(m.status, meta)],
                                    ]),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 2000,
                    textInputAction: TextInputAction.send,
                    onChanged: _onChanged,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(hintText: tr('Message'), isDense: true, counterText: ''),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: tr('Send'),
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send_rounded),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
