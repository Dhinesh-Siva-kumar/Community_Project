import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';
import 'package:tamilya/features/chat/presentation/emoji_panel.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/utils/share.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/reason_dialog.dart';
import '../../../../core/writing/writing.dart';
import '../../data/reels_repository.dart';
import '../../domain/reel.dart';
import '../reel_create_screen.dart' show ReelEditorResult;
import '../reels_providers.dart';
import 'reel_page.dart';
import 'reel_share_sheet.dart';

/// Wires a reel's buttons to the list ([controller]) that holds it.
/// [basePath] is where this reel's own hashtag/owner-edit navigation lands —
/// `/reels` normally, or `/admin/reels/watch` when the admin console reuses
/// the feed/viewer (see ReelsScreen.basePath).
ReelPageActions reelActionsFor(
  BuildContext context,
  WidgetRef ref,
  ReelListController controller,
  Reel reel, {
  String basePath = AppRoutes.reels,
}) {
  Future<void> guarded(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.message, error: true);
    }
  }

  return ReelPageActions(
    onLike: () => guarded(() => controller.toggleLike(reel.id)),
    onSave: () => guarded(() async {
      final saving = !reel.isSaved;
      await controller.toggleSave(reel.id);
      if (context.mounted) context.showSnack(saving ? tr('Saved to your reels') : tr('Removed from saved'));
    }),
    onComments: () => showReelComments(
      context,
      reel,
      onCountChanged: (delta) => controller.replace(reel.id, (r) => r.copyWith(comments: math.max(0, r.comments + delta))),
    ),
    onShare: () => showReelShareSheet(
      context,
      reel,
      onShareExternally: () async {
        await shareItem(context, ShareType.reel, reel.id, title: reel.caption.trim().isEmpty ? null : reel.caption.trim());
        try {
          final count = await ref.read(reelsRepositoryProvider).recordShare(reel.id);
          controller.replace(reel.id, (r) => r.copyWith(shares: count));
        } on ApiException {
          // The share itself worked; only the counter missed.
        }
      },
      // The server counts a reel sent in a chat as a share.
      onSentInChat: () => controller.replace(reel.id, (r) => r.copyWith(shares: r.shares + 1)),
    ),
    onMore: () => showReelReport(context, ref, reel),
    onOwnerMenu: () => _ownerMenu(context, ref, controller, reel, basePath: basePath),
    onAuthor: () => context.push(AppRoutes.memberProfile(reel.user.id)),
    onHashtag: (tag) => context.push(AppRoutes.reelsExploreFrom(basePath, hashtag: tag)),
    onFollow: () => guarded(() => controller.toggleFollow(reel.user.id, reel.user.followStatus)),
  );
}

/// The creator's menu: edit the details or delete the reel.
Future<void> _ownerMenu(
  BuildContext context,
  WidgetRef ref,
  ReelListController controller,
  Reel reel, {
  String basePath = AppRoutes.reels,
}) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(tr('Edit details')),
            onTap: () => Navigator.of(context).pop('edit'),
          ),
          ListTile(
            leading: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
            title: Text(tr('Delete reel'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            onTap: () => Navigator.of(context).pop('delete'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted || choice == null) return;
  if (choice == 'edit') {
    final result = await context.push<ReelEditorResult>(AppRoutes.reelEditFrom(basePath, reel.id));
    if (!context.mounted) return;
    if (result == ReelEditorResult.deleted) {
      controller.remove(reel.id);
    } else if (result == ReelEditorResult.saved) {
      // Show the new caption / status without reloading the whole list.
      try {
        final fresh = await ref.read(reelsRepositoryProvider).reel(reel.id);
        controller.replace(reel.id, (_) => fresh);
      } on ApiException {
        // Keep the old copy; it refreshes next time the list loads.
      }
    }
    return;
  }
  final ok = await confirmAction(
    context,
    title: tr('Delete this reel?'),
    message: tr('It will be removed from your reels. This cannot be undone.'),
    confirmLabel: tr('Delete'),
    destructive: true,
  );
  if (!ok || !context.mounted) return;
  try {
    await ref.read(reelsRepositoryProvider).delete(reel.id);
    controller.remove(reel.id);
    ref.invalidate(myReelsProvider(MyReelsList.mine));
    if (context.mounted) context.showSnack(tr('Reel deleted.'));
  } on ApiException catch (e) {
    if (context.mounted) context.showSnack(e.message, error: true);
  }
}

// ── Comments ──────────────────────────────────────────────────────────────

Future<void> showReelComments(BuildContext context, Reel reel, {required ValueChanged<int> onCountChanged}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scroll) => _CommentsSheet(reel: reel, scroll: scroll, onCountChanged: onCountChanged),
    ),
  );
}

class _CommentsSheet extends ConsumerStatefulWidget {
  const _CommentsSheet({required this.reel, required this.scroll, required this.onCountChanged});

  final Reel reel;
  final ScrollController scroll;
  final ValueChanged<int> onCountChanged;

  @override
  ConsumerState<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<_CommentsSheet> {
  final _text = TextEditingController();
  bool _sending = false;
  bool _fixingGrammar = false;
  String? _grammarUndo;
  String? _grammarMessage;
  bool _grammarMessageIsError = false;

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_maybeLoadMore);
    _text.dispose();
    super.dispose();
  }

  void _maybeLoadMore() {
    final s = widget.scroll;
    if (s.hasClients && s.position.extentAfter < 300) {
      ref.read(reelCommentsProvider(widget.reel.id).notifier).loadMore().catchError((Object _) {});
    }
  }

  Future<void> _fixGrammar() async {
    final text = _text.text.trim();
    if (text.isEmpty || _fixingGrammar) return;
    setState(() {
      _fixingGrammar = true;
      _grammarMessage = null;
    });
    try {
      final result = await ref.read(writingRepositoryProvider).fixGrammar(text);
      if (!mounted) return;
      setState(() {
        _fixingGrammar = false;
        if (result.changed) {
          _grammarUndo = _text.text;
          _text.text = result.corrected;
          _grammarMessage = null;
        } else {
          _grammarMessage = tr('No changes needed.');
          _grammarMessageIsError = false;
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _fixingGrammar = false;
        _grammarMessage = e.message;
        _grammarMessageIsError = true;
      });
    }
  }

  void _undoGrammar() {
    final previous = _grammarUndo;
    if (previous == null) return;
    setState(() {
      _text.text = previous;
      _grammarUndo = null;
    });
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref.read(reelCommentsProvider(widget.reel.id).notifier).add(text);
      _text.clear();
      widget.onCountChanged(1);
      if (mounted) {
        setState(() {
          _grammarUndo = null;
          _grammarMessage = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(ReelComment comment) async {
    final ok = await confirmAction(
      context,
      title: tr('Delete comment?'),
      message: tr('This removes it for everyone. It cannot be undone.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(reelCommentsProvider(widget.reel.id).notifier).delete(comment.id);
      widget.onCountChanged(-1);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final comments = ref.watch(reelCommentsProvider(widget.reel.id));
    final maxLength = ref.watch(reelConfigProvider).value?.commentMaxLength ?? 500;
    final theme = Theme.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(
            children: [
              Text(tr('Comments'), style: theme.textTheme.titleMedium),
              const SizedBox(width: 8),
              Text(compactCount(widget.reel.comments), style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: comments.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: TextButton.icon(
                onPressed: () => ref.invalidate(reelCommentsProvider(widget.reel.id)),
                icon: const Icon(Icons.refresh),
                label: Text(tr('Retry')),
              ),
            ),
            data: (state) => state.items.isEmpty
                ? ListView(
                    controller: widget.scroll,
                    children: [
                      const SizedBox(height: 48),
                      Icon(Icons.forum_outlined, size: 40, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(height: 8),
                      Text(tr('No comments yet. Start the conversation.'), textAlign: TextAlign.center),
                    ],
                  )
                : ListView.separated(
                    controller: widget.scroll,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: state.items.length + (state.loadingMore ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(height: 4),
                    itemBuilder: (context, i) {
                      if (i >= state.items.length) {
                        return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
                      }
                      final c = state.items[i];
                      return ListTile(
                        leading: AppAvatar(name: c.user.name, imagePath: c.user.avatar, size: 36),
                        title: Text.rich(TextSpan(children: [
                          TextSpan(text: c.user.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (c.createdAt != null)
                            TextSpan(
                              text: '  ${timeAgo(c.createdAt!)}',
                              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                            ),
                        ])),
                        subtitle: Text(c.content, style: theme.textTheme.bodyMedium),
                        trailing: c.canDelete
                            ? IconButton(
                                tooltip: tr('Delete'),
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _delete(c),
                              )
                            : null,
                        onTap: () => context.push(AppRoutes.memberProfile(c.user.id)),
                      );
                    },
                  ),
          ),
        ),
        const Divider(height: 1),
        if (_grammarUndo != null || _grammarMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Row(
              children: [
                if (_grammarUndo != null) ...[
                  Expanded(child: Text(tr('Grammar fixed.'), style: theme.textTheme.bodySmall)),
                  TextButton(onPressed: _undoGrammar, child: Text(tr('Undo'))),
                ] else
                  Expanded(
                    child: Text(
                      _grammarMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(color: _grammarMessageIsError ? theme.colorScheme.error : null),
                    ),
                  ),
              ],
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(12, 8, 8, 8 + MediaQuery.viewInsetsOf(context).bottom),
          child: Row(
            children: [
              IconButton(
                tooltip: tr('Emoji'),
                onPressed: _sending ? null : () => showEmojiSheet(context, _text, maxLength: maxLength),
                icon: const Icon(Icons.emoji_emotions_outlined),
              ),
              Expanded(
                child: TextField(
                  controller: _text,
                  enabled: !_sending,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: maxLength,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  onChanged: (_) => setState(() {
                    _grammarUndo = null;
                    _grammarMessage = null;
                  }),
                  decoration: InputDecoration(
                    hintText: tr('Add a comment…'),
                    counterText: '',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                ),
              ),
              IconButton(
                tooltip: tr('Fix grammar'),
                onPressed: (_sending || _fixingGrammar || _text.text.trim().isEmpty) ? null : _fixGrammar,
                icon: _fixingGrammar
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.auto_fix_high_outlined),
              ),
              IconButton.filled(
                tooltip: tr('Send'),
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Report ────────────────────────────────────────────────────────────────

Future<void> showReelReport(BuildContext context, WidgetRef ref, Reel reel) async {
  final reason = await showModalBottomSheet<ReelReportReason>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(tr('Report this reel'), style: Theme.of(context).textTheme.titleMedium),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(tr('Our team reviews every report. The creator is not told who reported.')),
          ),
          for (final r in ReelReportReason.values)
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: Text(tr(r.label)),
              onTap: () => Navigator.of(context).pop(r),
            ),
        ],
      ),
    ),
  );
  if (reason == null || !context.mounted) return;
  String? details;
  if (reason == ReelReportReason.other || reason == ReelReportReason.copyright) {
    details = await showReasonDialog(
      context,
      title: tr('Tell us more'),
      confirmLabel: tr('Send report'),
      // The server requires a description for "Other".
      mustProvide: reason == ReelReportReason.other,
    );
    if (details == null || !context.mounted) return;
  }
  try {
    await ref.read(reelsRepositoryProvider).report(reel.id, reason, details: details);
    if (context.mounted) context.showSnack(tr('Thanks. Our team will review this reel.'));
  } on ApiException catch (e) {
    if (context.mounted) context.showSnack(e.message, error: true);
  }
}
