import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../data/chat_repository.dart';
import 'chat_providers.dart';

const _maxForwardTargets = 5;

/// Forward-to picker: recent conversations (the loaded inbox) with a client-side
/// name filter, multi-select up to 5 — mirrors the web forward dialog.
class ForwardPickerScreen extends ConsumerStatefulWidget {
  const ForwardPickerScreen({super.key, required this.messageId});

  final String messageId;

  @override
  ConsumerState<ForwardPickerScreen> createState() => _ForwardPickerScreenState();
}

class _ForwardPickerScreenState extends ConsumerState<ForwardPickerScreen> {
  final _query = TextEditingController();
  final _selected = <String>{};
  bool _sending = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _toggle(String conversationId) {
    setState(() {
      if (_selected.contains(conversationId)) {
        _selected.remove(conversationId);
      } else if (_selected.length >= _maxForwardTargets) {
        context.showSnack(tr('You can forward to up to 5 chats at a time.'));
      } else {
        _selected.add(conversationId);
      }
    });
  }

  Future<void> _send() async {
    if (_selected.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final results = await ref.read(chatRepositoryProvider).forward(widget.messageId, _selected.toList());
      final sent = results.where((r) => r.sent).length;
      final failed = results.length - sent;
      if (!mounted) return;
      if (failed == 0) {
        context.showSnack(tr('Forwarded to {n} chats').replaceAll('{n}', '$sent'));
      } else if (sent == 0) {
        context.showSnack(tr('Forwarding failed for all selected chats.'), error: true);
      } else {
        context.showSnack(
          tr('Sent to {sent}, failed for {failed}').replaceAll('{sent}', '$sent').replaceAll('{failed}', '$failed'),
        );
      }
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final conversations = ref.watch(chatConversationsProvider);
    final q = _query.text.trim().toLowerCase();
    return Scaffold(
      appBar: AppBar(title: Text(tr('Forward message'))),
      body: SafeArea(
        child: AsyncSection<List<ChatConversation>>(
          value: conversations,
          onRetry: () => ref.invalidate(chatConversationsProvider),
          data: (list) {
            final shown = q.isEmpty ? list : list.where((c) => c.otherName.toLowerCase().contains(q)).toList();
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search),
                    hintText: tr('Search conversations'),
                  ),
                ),
              ),
              if (_selected.length >= _maxForwardTargets)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    tr('You can forward to up to 5 chats at a time.'),
                    style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
                  ),
                ),
              Expanded(
                child: shown.isEmpty
                    ? Center(
                        child: Text(
                          tr(list.isEmpty ? 'No conversations to forward to yet.' : 'No matches.'),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.only(bottom: 88),
                        children: [
                          for (final c in shown)
                            CheckboxListTile(
                              value: _selected.contains(c.id),
                              onChanged: (_) => _toggle(c.id),
                              secondary: AppAvatar(name: c.otherName, imagePath: c.otherAvatar, size: 36),
                              title: Text(c.otherName, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                        ],
                      ),
              ),
            ]);
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _selected.isEmpty || _sending ? null : _send,
        icon: _sending
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.send),
        label: Text(_sending ? tr('Sending…') : '${tr('Send')}${_selected.isEmpty ? '' : ' (${_selected.length})'}'),
      ),
    );
  }
}
