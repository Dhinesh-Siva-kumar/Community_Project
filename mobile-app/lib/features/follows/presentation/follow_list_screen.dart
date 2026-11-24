import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../data/follow_repository.dart';

/// Followers / Following list, and (own profile only) incoming follow
/// Requests — pushed at `/members/:userId/followers|following|requests`.
class FollowListScreen extends ConsumerStatefulWidget {
  const FollowListScreen({super.key, required this.userId, required this.mode});

  final String userId;
  final String mode; // 'followers' | 'following' | 'requests'

  @override
  ConsumerState<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends ConsumerState<FollowListScreen> {
  final _query = TextEditingController();
  Timer? _debounce;

  List<FollowListItem> _items = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 0;
  final Map<String, String> _rowBusy = {};

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<Paged<FollowListItem>> _fetch(int page) {
    final repo = ref.read(followRepositoryProvider);
    final q = _query.text.trim().isEmpty ? null : _query.text.trim();
    if (widget.mode == 'followers') return repo.followers(widget.userId, page: page, search: q);
    if (widget.mode == 'following') return repo.following(widget.userId, page: page, search: q);
    return repo.requests(page: page);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await _fetch(1);
      if (!mounted) return;
      setState(() {
        _items = r.items;
        _hasMore = r.hasMore;
        _page = 1;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final r = await _fetch(_page + 1);
      if (!mounted) return;
      setState(() {
        _items = [..._items, ...r.items];
        _hasMore = r.hasMore;
        _page += 1;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => unawaited(_load()));
  }

  void _setRowBusy(String id, String? action) {
    setState(() {
      if (action == null) {
        _rowBusy.remove(id);
      } else {
        _rowBusy[id] = action;
      }
    });
  }

  Future<void> _toggleFollow(FollowListItem item) async {
    if (_rowBusy.containsKey(item.id)) return;
    final willFollow = !item.isFollowing;
    _setRowBusy(item.id, willFollow ? 'follow' : 'unfollow');
    try {
      final repo = ref.read(followRepositoryProvider);
      final r = willFollow ? await repo.follow(item.id) : await repo.unfollow(item.id);
      if (!mounted) return;
      setState(() {
        _items = _items.map((it) => it.id == item.id ? it.copyWith(isFollowing: r.followStatus == 'ACCEPTED') : it).toList();
      });
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      _setRowBusy(item.id, null);
    }
  }

  Future<void> _removeFollower(FollowListItem item) async {
    if (_rowBusy.containsKey(item.id)) return;
    _setRowBusy(item.id, 'remove');
    try {
      await ref.read(followRepositoryProvider).removeFollower(item.id);
      if (mounted) setState(() => _items = _items.where((it) => it.id != item.id).toList());
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      _setRowBusy(item.id, null);
    }
  }

  Future<void> _acceptRequest(FollowListItem item) async {
    if (_rowBusy.containsKey(item.id)) return;
    _setRowBusy(item.id, 'accept');
    try {
      await ref.read(followRepositoryProvider).acceptRequest(item.id);
      if (mounted) {
        setState(() => _items = _items.where((it) => it.id != item.id).toList());
        context.showSnack(tr('Follow request accepted'));
      }
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      _setRowBusy(item.id, null);
    }
  }

  Future<void> _rejectRequest(FollowListItem item) async {
    if (_rowBusy.containsKey(item.id)) return;
    _setRowBusy(item.id, 'reject');
    try {
      await ref.read(followRepositoryProvider).rejectRequest(item.id);
      if (mounted) setState(() => _items = _items.where((it) => it.id != item.id).toList());
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      _setRowBusy(item.id, null);
    }
  }

  Widget _row(FollowListItem item) {
    final me = ref.watch(currentUserProvider)?.id;
    final busy = _rowBusy[item.id];
    final isOwnFollowers = widget.mode == 'followers' && widget.userId == me;

    Widget trailing;
    if (widget.mode == 'requests') {
      trailing = Row(mainAxisSize: MainAxisSize.min, children: [
        FilledButton(
          onPressed: busy == null ? () => _acceptRequest(item) : null,
          child: busy == 'accept'
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(tr('Accept')),
        ),
        const SizedBox(width: 6),
        OutlinedButton(
          onPressed: busy == null ? () => _rejectRequest(item) : null,
          child: busy == 'reject'
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(tr('Decline')),
        ),
      ]);
    } else {
      trailing = Row(mainAxisSize: MainAxisSize.min, children: [
        item.isFollowing
            ? OutlinedButton(
                onPressed: busy == null ? () => _toggleFollow(item) : null,
                child: busy != null
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(tr('Following')),
              )
            : FilledButton(
                onPressed: busy == null ? () => _toggleFollow(item) : null,
                child: busy != null
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(tr('Follow')),
              ),
        if (isOwnFollowers) ...[
          const SizedBox(width: 6),
          TextButton(
            onPressed: busy == null ? () => _removeFollower(item) : null,
            child: Text(tr('Remove')),
          ),
        ],
      ]);
    }

    return ListTile(
      leading: AppAvatar(name: item.displayName, imagePath: item.avatar, size: 44),
      title: Text(item.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('@${item.userName}', maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: trailing,
      onTap: () => context.push(AppRoutes.memberProfile(item.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.mode) {
      'followers' => tr('Followers'),
      'following' => tr('Following'),
      _ => tr('Follow requests'),
    };

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: NotificationListener<ScrollEndNotification>(
          onNotification: (n) {
            if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200) unawaited(_loadMore());
            return false;
          },
          child: ListView(
            children: [
              if (widget.mode != 'requests')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: TextField(
                    controller: _query,
                    onChanged: _onQueryChanged,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(isDense: true, prefixIcon: const Icon(Icons.search), hintText: tr('Search')),
                  ),
                ),
              if (_loading)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
              else if (_items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    widget.mode == 'requests' ? tr('No pending follow requests.') : tr('No one to show yet.'),
                    textAlign: TextAlign.center,
                  ),
                )
              else ...[
                for (final item in _items) _row(item),
                if (_loadingMore) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
