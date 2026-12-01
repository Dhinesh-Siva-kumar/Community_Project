import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/async_section.dart';
import '../data/chat_repository.dart';
import 'chat_providers.dart';
import 'chat_settings_screen.dart';
import 'chat_thread_screen.dart';

export 'chat_thread_screen.dart';

/// The Messages page: every conversation, newest first, plus "New message".
class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({super.key, this.basePath = AppRoutes.messages});

  /// Which shell this page is mounted in, so threads open alongside it:
  /// `/messages` for members, `/admin/messages` for the console.
  final String basePath;

  Future<void> _newMessage(BuildContext context) async {
    final conv = await Navigator.of(context).push<ChatConversation>(
      MaterialPageRoute(builder: (_) => const NewMessageScreen()),
    );
    if (conv != null && context.mounted) {
      await context.push('$basePath/${Uri.encodeComponent(conv.id)}', extra: conv.otherName);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(
          title: Text(tr('Messages')),
          actions: [
            IconButton(
              tooltip: tr('Chat settings'),
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ChatSettingsScreen()),
              ),
            ),
          ],
        ),
        body: SafeArea(child: ChatInboxList(basePath: basePath)),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _newMessage(context),
          icon: const Icon(Icons.edit_square),
          label: Text(tr('New message')),
        ),
      );
}

/// One row per conversation, newest first, with a search box. Updates live.
/// Used by the Messages page and the Student Connect Chats tab.
class ChatInboxList extends ConsumerStatefulWidget {
  const ChatInboxList({super.key, this.basePath = AppRoutes.messages});

  /// Prefix the opened thread is pushed under (see [MessagesScreen.basePath]).
  /// Student Connect's Chats tab keeps the member default.
  final String basePath;

  @override
  ConsumerState<ChatInboxList> createState() => _ChatInboxListState();
}

enum _InboxFilter { all, unread, online, requests }

class _ChatInboxListState extends ConsumerState<ChatInboxList> {
  final _query = TextEditingController();
  _InboxFilter _filter = _InboxFilter.all;

  /// Older pages loaded with "Load older"; the provider itself always holds the newest page.
  final _older = <ChatConversation>[];
  bool _hasMore = true;
  bool _loadingMore = false;

  Future<void> _loadMore(List<ChatConversation> first) async {
    final last = _older.isNotEmpty ? _older.last : first.last;
    final before = last.lastMessageAt?.toUtc().toIso8601String();
    if (before == null || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ref.read(chatRepositoryProvider).conversations(before: before);
      if (!mounted) return;
      setState(() {
        final known = {...first.map((c) => c.id), ..._older.map((c) => c.id)};
        _older.addAll(page.where((c) => !known.contains(c.id)));
        _hasMore = page.length >= chatInboxPageSize;
      });
    } on Object {
      if (mounted) context.showSnack(tr("Couldn't load more conversations."), error: true);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Chat settings' "Message requests" row brings the user back here on that filter.
    ref.listen(inboxRequestsJumpProvider, (_, _) => setState(() => _filter = _InboxFilter.requests));
    final showingRequests = _filter == _InboxFilter.requests;
    final threads = ref.watch(showingRequests ? chatRequestsProvider : chatConversationsProvider);
    final requestCount = ref.watch(chatRequestCountProvider).value ?? 0;
    final q = _query.text.trim().toLowerCase();
    return RefreshIndicator(
      onRefresh: () {
        ref.invalidate(chatRequestCountProvider);
        return ref.refresh((showingRequests ? chatRequestsProvider : chatConversationsProvider).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        children: [
          AsyncSection<List<ChatConversation>>(
            value: threads,
            onRetry: () => ref.invalidate(showingRequests ? chatRequestsProvider : chatConversationsProvider),
            data: (firstPage) {
              // The newest page replaces its own range; older pages already loaded stay below it.
              final ids = firstPage.map((c) => c.id).toSet();
              final items = [...firstPage, ..._older.where((c) => !ids.contains(c.id))];
              if (items.isEmpty && !showingRequests && requestCount == 0) {
                return EmptyHint(
                  message: tr('No conversations yet. Open a member\'s profile and tap Message to start one.'),
                  icon: Icons.chat_bubble_outline,
                );
              }
              final shown = items
                  .where((t) => switch (_filter) {
                        _InboxFilter.all => true,
                        _InboxFilter.unread => t.unread > 0,
                        _InboxFilter.online => t.online,
                        _InboxFilter.requests => true,
                      })
                  .where((t) => q.isEmpty || t.otherName.toLowerCase().contains(q) || (t.lastMessage ?? '').toLowerCase().contains(q))
                  .toList();
              return Column(children: [
                TextField(
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search),
                    hintText: tr('Search conversations'),
                    suffixIcon: q.isEmpty
                        ? null
                        : IconButton(
                            tooltip: tr('Clear search'),
                            onPressed: () => setState(_query.clear),
                            icon: const Icon(Icons.close),
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(spacing: 8, children: [
                    for (final f in _InboxFilter.values)
                      if (f != _InboxFilter.requests || requestCount > 0 || showingRequests)
                      ChoiceChip(
                        label: Text(f == _InboxFilter.requests && requestCount > 0
                            ? '${tr('Requests')} ($requestCount)'
                            : tr(switch (f) {
                                _InboxFilter.all => 'All',
                                _InboxFilter.unread => 'Unread',
                                _InboxFilter.online => 'Online',
                                _InboxFilter.requests => 'Requests',
                              })),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                  ]),
                ),
                const SizedBox(height: 8),
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      showingRequests ? tr('No message requests.') : tr('No conversations match your search.'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (final t in shown) _InboxRow(thread: t, basePath: widget.basePath),
                if (!showingRequests && _hasMore && firstPage.length >= chatInboxPageSize)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: TextButton(
                      onPressed: _loadingMore ? null : () => unawaited(_loadMore(firstPage)),
                      child: _loadingMore
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(tr('Load older conversations')),
                    ),
                  ),
              ]);
            },
          ),
        ],
      ),
    );
  }
}

class _InboxRow extends ConsumerWidget {
  const _InboxRow({required this.thread, required this.basePath});

  final ChatConversation thread;
  final String basePath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = thread;
    final theme = Theme.of(context);
    final unread = t.unread > 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: PresenceAvatar(name: t.otherName, imagePath: t.otherAvatar, online: t.online),
        title: Text(
          t.otherName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: unread ? FontWeight.w700 : FontWeight.w600),
        ),
        subtitle: Text(
          t.lastMessage ?? tr('No messages yet'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: unread ? theme.colorScheme.onSurface : theme.colorScheme.onSurfaceVariant,
            fontWeight: unread ? FontWeight.w600 : null,
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (t.lastMessageAt != null) Text(timeAgo(t.lastMessageAt!), style: const TextStyle(fontSize: 11)),
            if (unread) ...[const SizedBox(height: 4), Badge(label: Text('${t.unread}'))],
          ],
        ),
        onTap: () async {
          await context.push('$basePath/${Uri.encodeComponent(t.id)}', extra: t.otherName);
          ref
            ..invalidate(chatConversationsProvider)
            ..invalidate(chatRequestsProvider)
            ..invalidate(chatRequestCountProvider);
        },
      ),
    );
  }
}

/// Matches the web Messages page's short-page-then-expand sizes.
const _suggestPage = 6;
const _suggestExpanded = 18;

final _chatSuggestionsProvider = FutureProvider.autoDispose<List<ChatContact>>(
  (ref) => ref.watch(chatRepositoryProvider).suggestions(limit: _suggestPage),
);

/// Pick someone to message: member search, with suggestions before typing.
/// Pops the conversation (existing or new) with that person.
class NewMessageScreen extends ConsumerStatefulWidget {
  const NewMessageScreen({super.key});

  @override
  ConsumerState<NewMessageScreen> createState() => _NewMessageScreenState();
}

class _NewMessageScreenState extends ConsumerState<NewMessageScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<ChatContact>? _results;
  Object? _error;
  bool _searching = false;
  String? _starting;

  bool _suggestionsExpanded = false;
  bool _expandingSuggestions = false;
  List<ChatContact>? _expandedSuggestions;

  Future<void> _toggleSuggestions() async {
    if (_suggestionsExpanded) {
      setState(() {
        _suggestionsExpanded = false;
        _expandedSuggestions = null;
      });
      return;
    }
    setState(() {
      _suggestionsExpanded = true;
      _expandingSuggestions = true;
    });
    try {
      final list = await ref.read(chatRepositoryProvider).suggestions(limit: _suggestExpanded);
      if (mounted) setState(() => _expandedSuggestions = list);
    } on Object {
      // Keep the short page visible; the toggle can be tried again.
    } finally {
      if (mounted) setState(() => _expandingSuggestions = false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      setState(() {
        _results = null;
        _error = null;
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 300), () => unawaited(_search(q)));
  }

  Future<void> _search(String q) async {
    try {
      final found = await ref.read(chatRepositoryProvider).searchMembers(q);
      if (!mounted || _query.text.trim() != q) return;
      setState(() {
        _results = found;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _start(ChatContact c) async {
    if (_starting != null) return;
    setState(() => _starting = c.id);
    try {
      final conv = await ref.read(chatRepositoryProvider).start(c.id);
      if (mounted) Navigator.of(context).pop(conv);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _starting = null);
    }
  }

  Widget _row(ChatContact c) {
    final shared = c.sharedCommunities;
    final subtitle = c.subtitle ??
        (shared > 0 ? tr('{n} communities in common').replaceAll('{n}', '$shared') : null);
    return ListTile(
      leading: PresenceAvatar(name: c.name, imagePath: c.avatar, online: c.online),
      title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: subtitle == null ? null : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: _starting == c.id
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.chevron_right),
      onTap: () => _start(c),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final searching = _query.text.trim().length >= 2;
    final suggestions = ref.watch(_chatSuggestionsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(tr('New message'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                controller: _query,
                autofocus: true,
                onChanged: _onChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  hintText: tr('Search members by name'),
                ),
              ),
            ),
            if (searching) ...[
              if (_searching && _results == null)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                InlineError(message: AsyncSection.errorMessage(_error), onRetry: () => _search(_query.text.trim()))
              else if ((_results ?? const []).isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(tr('No members found.'), textAlign: TextAlign.center),
                )
              else
                for (final c in _results!) _row(c),
            ] else
              ...suggestions.when(
                loading: () => const [Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))],
                error: (_, _) => const <Widget>[],
                data: (list) {
                  final shown = _expandedSuggestions ?? list;
                  if (shown.isEmpty) {
                    return <Widget>[
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          tr('Type at least 2 letters to find a member.'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ),
                    ];
                  }
                  return [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(tr('Suggested'), style: theme.textTheme.titleSmall),
                          TextButton(
                            onPressed: _expandingSuggestions ? null : _toggleSuggestions,
                            child: Text(tr(_suggestionsExpanded ? 'Show less' : 'See all')),
                          ),
                        ],
                      ),
                    ),
                    if (_expandingSuggestions)
                      const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
                    for (final c in shown) _row(c),
                  ];
                },
              ),
          ],
        ),
      ),
    );
  }
}
