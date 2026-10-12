import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../data/student_connect_repository.dart';

final chatThreadsProvider = FutureProvider.autoDispose<List<ChatThread>>(
  (ref) => ref.watch(studentConnectRepositoryProvider).threads(),
);

/// Chats tab: one row per conversation, newest first.
class ChatThreadsTab extends ConsumerWidget {
  const ChatThreadsTab({super.key});

  static String chatPath(String threadId) => '/student-connect/chat/${Uri.encodeComponent(threadId)}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final threads = ref.watch(chatThreadsProvider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(chatThreadsProvider.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          AsyncSection<List<ChatThread>>(
            value: threads,
            onRetry: () => ref.invalidate(chatThreadsProvider),
            data: (items) => items.isEmpty
                ? EmptyHint(
                    message: tr('No chats yet. Once a connection is accepted you can message here.'),
                    icon: Icons.chat_bubble_outline,
                  )
                : Column(children: [
                    for (final t in items)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: AppAvatar(name: t.firstName),
                          title: Text(t.firstName, style: TextStyle(fontWeight: t.unread > 0 ? FontWeight.w700 : null)),
                          subtitle: Text(t.lastMessage ?? t.course ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (t.lastMessageAt != null) Text(timeAgo(t.lastMessageAt!), style: const TextStyle(fontSize: 11)),
                              if (t.unread > 0) Badge(label: Text(tr('${t.unread}'))),
                            ],
                          ),
                          onTap: () async {
                            await context.push(chatPath(t.id), extra: t.firstName);
                            ref.invalidate(chatThreadsProvider);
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

/// One conversation. Polls for new messages every few seconds while open.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.threadId, this.title});

  final String threadId;
  final String? title;

  static const pollEvery = Duration(seconds: 5);

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<ChatMessage>? _messages;
  Object? _error;
  bool _sending = false;
  Timer? _timer;

  StudentConnectRepository get _repo => ref.read(studentConnectRepositoryProvider);

  @override
  void initState() {
    super.initState();
    // A leftover snack would sit on top of the message box.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    });
    unawaited(_load(initial: true));
    _timer = Timer.periodic(ChatScreen.pollEvery, (_) => unawaited(_load()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool initial = false}) async {
    try {
      final msgs = await _repo.messages(widget.threadId);
      if (!mounted) return;
      final grew = (_messages?.length ?? 0) != msgs.length || (_messages?.lastOrNull?.id != msgs.lastOrNull?.id);
      setState(() {
        _messages = msgs;
        _error = null;
      });
      if (grew) {
        unawaited(_repo.markRead(widget.threadId).catchError((Object _) {}));
        _toBottom();
      }
    } catch (e) {
      if (mounted && initial) setState(() => _error = e);
    }
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final m = await _repo.send(widget.threadId, text);
      _input.clear();
      if (mounted) setState(() => _messages = [...?_messages, m]);
      _toBottom();
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider)?.id;
    final scheme = Theme.of(context).colorScheme;
    final messages = _messages;

    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? 'Chat')),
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
                                    if (m.createdAt != null)
                                      Text(
                                        DateFormat('d MMM, HH:mm').format(m.createdAt!),
                                        style: TextStyle(fontSize: 10, color: mine ? AppColors.stone600 : scheme.onSurfaceVariant),
                                      ),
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
