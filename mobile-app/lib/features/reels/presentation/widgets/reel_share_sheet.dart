import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../chat/data/chat_repository.dart';
import '../../../chat/data/chat_socket.dart';
import '../../../chat/presentation/chat_providers.dart';
import '../../domain/reel.dart';

/// Share sheet for a reel: send it to someone in Messages (it shows there as a
/// reel card), or hand the link to another app.
///
/// [onShareExternally] runs after the sheet closes when "Other apps" is picked;
/// [onSentInChat] runs for every chat the reel was sent to (the server counts
/// that as a share).
Future<void> showReelShareSheet(
  BuildContext context,
  Reel reel, {
  required Future<void> Function() onShareExternally,
  required VoidCallback onSentInChat,
}) async {
  final external = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      builder: (context, scroll) => _ReelShareSheet(reel: reel, scroll: scroll, onSent: onSentInChat),
    ),
  );
  if (external == true) await onShareExternally();
}

class _ReelShareSheet extends ConsumerStatefulWidget {
  const _ReelShareSheet({required this.reel, required this.scroll, required this.onSent});

  final Reel reel;
  final ScrollController scroll;
  final VoidCallback onSent;

  @override
  ConsumerState<_ReelShareSheet> createState() => _ReelShareSheetState();
}

class _ReelShareSheetState extends ConsumerState<_ReelShareSheet> {
  final _query = TextEditingController();
  final _sending = <String>{};
  final _sent = <String>{};

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _send(ChatConversation c) async {
    if (_sending.contains(c.id) || _sent.contains(c.id)) return;
    setState(() => _sending.add(c.id));
    try {
      await ref.read(chatSocketProvider).send(c.id, '', reelId: widget.reel.id);
      if (!mounted) return;
      setState(() => _sent.add(c.id));
      widget.onSent();
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } catch (_) {
      if (mounted) context.showSnack(tr("Couldn't send. Please try again."), error: true);
    } finally {
      if (mounted) setState(() => _sending.remove(c.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // "Send in a message" exists only while chat is switched on server-side (CHAT_ENABLED).
    final chatOn = ref.watch(chatEnabledProvider).value ?? false;
    final chats = chatOn ? ref.watch(chatConversationsProvider) : const AsyncValue<List<ChatConversation>>.data([]);
    final q = _query.text.trim().toLowerCase();

    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(tr('Share this reel'), style: theme.textTheme.titleMedium),
        ),
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.ios_share)),
          title: Text(tr('Other apps')),
          subtitle: Text(tr('WhatsApp, copy link and more')),
          onTap: () => Navigator.of(context).pop(true),
        ),
        if (chatOn) ...[
        const Divider(height: 24),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(tr('Send in a message'), style: theme.textTheme.titleSmall),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: TextField(
            controller: _query,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search),
              hintText: tr('Search chats'),
            ),
          ),
        ),
        ...chats.when(
          loading: () => const [Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))],
          error: (e, _) => [
            ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(tr("Couldn't load your chats.")),
              trailing: TextButton(onPressed: () => ref.invalidate(chatConversationsProvider), child: Text(tr('Retry'))),
            ),
          ],
          data: (list) {
            final shown = q.isEmpty ? list : list.where((c) => c.otherName.toLowerCase().contains(q)).toList();
            if (shown.isEmpty) {
              return [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Text(
                    list.isEmpty
                        ? tr("No chats yet. Open a member's profile and tap Message to start one.")
                        : tr('No chats match your search.'),
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ];
            }
            return [
              for (final c in shown)
                ListTile(
                  leading: AppAvatar(name: c.otherName, imagePath: c.otherAvatar),
                  title: Text(c.otherName, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: _sent.contains(c.id)
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.check, size: 18, color: theme.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Text(tr('Sent'), style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                        ])
                      : FilledButton.tonal(
                          onPressed: _sending.contains(c.id) ? null : () => _send(c),
                          child: _sending.contains(c.id)
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : Semantics(label: tr('Send to {name}').replaceAll('{name}', c.otherName), child: Text(tr('Send'))),
                        ),
                ),
            ];
          },
        ),
        ],
      ],
    );
  }
}
