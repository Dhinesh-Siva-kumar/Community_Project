import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/loading_button.dart';
import '../data/admin_tools_repository.dart';

/// Notification kinds an admin can send (same list as the web).
const broadcastTypes = <(String, String)>[
  ('COMMUNITY_POST', 'Community post'),
  ('POST_APPROVED', 'Post approved'),
  ('POST_REJECTED', 'Post rejected'),
  ('NEW_COMMENT', 'New comment'),
  ('NEW_LIKE', 'New like'),
  ('USER_BLOCKED', 'Account blocked'),
  ('USER_UNBLOCKED', 'Account unblocked'),
  ('TRUST_GRANTED', 'Trust granted'),
  ('EVENT_CREATED', 'Event created'),
  ('JOB_POSTED', 'Job posted'),
];

/// Send an in-app notification to everyone, a role, or one member — the web
/// Users page's "Send notification". Pass [user] to start with that person.
class AdminBroadcastScreen extends ConsumerStatefulWidget {
  const AdminBroadcastScreen({super.key, this.user});

  final AdminUser? user;

  @override
  ConsumerState<AdminBroadcastScreen> createState() => _AdminBroadcastScreenState();
}

class _AdminBroadcastScreenState extends ConsumerState<AdminBroadcastScreen> {
  final _message = TextEditingController();
  final _search = TextEditingController();
  late String _recipient = widget.user == null ? 'all' : 'user';
  String _role = 'USER';
  String _type = 'COMMUNITY_POST';
  late AdminUser? _user = widget.user;
  List<AdminUser> _results = const [];
  Timer? _debounce;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _message.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _message.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    final q = v.trim();
    if (q.length < 2) {
      setState(() => _results = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final page = await ref.read(adminToolsRepositoryProvider).users(search: q);
        if (mounted && _search.text.trim() == q) setState(() => _results = page.items.take(8).toList());
      } on ApiException {
        if (mounted) setState(() => _results = const []);
      }
    });
  }

  bool get _canSend {
    final m = _message.text.trim();
    return m.isNotEmpty && m.length <= 500 && (_recipient != 'user' || _user != null) && !_sending;
  }

  Future<void> _send() async {
    if (!_canSend) return;
    if (_recipient == 'all') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr('Send to everyone?')),
          content: Text(tr('Every active member gets this notification.')),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Cancel'))),
            FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(tr('Send'))),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final sent = await ref.read(adminToolsRepositoryProvider).broadcast(
            type: _type,
            message: _message.text,
            role: _recipient == 'role' ? _role : null,
            userId: _recipient == 'user' ? _user?.id : null,
          );
      if (!mounted) return;
      context.showSnack(tr('Sent to {n} people').replaceAll('{n}', '$sent'));
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final length = _message.text.length;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Send notification'))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text(tr('Send to'), style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'all', icon: const Icon(Icons.groups_outlined), label: Text(tr('Everyone'))),
              ButtonSegment(value: 'role', icon: const Icon(Icons.badge_outlined), label: Text(tr('By role'))),
              ButtonSegment(value: 'user', icon: const Icon(Icons.person_outline), label: Text(tr('One person'))),
            ],
            selected: {_recipient},
            onSelectionChanged: (s) => setState(() => _recipient = s.first),
          ),
          const SizedBox(height: 12),
          if (_recipient == 'role')
            DropdownButtonFormField<String>(
              initialValue: _role,
              decoration: InputDecoration(labelText: tr('Role')),
              items: [
                DropdownMenuItem(value: 'USER', child: Text(tr('Members'))),
                DropdownMenuItem(value: 'ADMIN', child: Text(tr('Admins'))),
                DropdownMenuItem(value: 'SUPER_ADMIN', child: Text(tr('Super admins'))),
              ],
              onChanged: (v) => setState(() => _role = v ?? 'USER'),
            ),
          if (_recipient == 'user') ...[
            if (_user != null)
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: AppAvatar(name: _user!.name, imagePath: _user!.avatar),
                  title: Text(_user!.name),
                  subtitle: Text('@${_user!.userName}'),
                  trailing: IconButton(
                    tooltip: tr('Change'),
                    onPressed: () => setState(() => _user = null),
                    icon: const Icon(Icons.close),
                  ),
                ),
              )
            else ...[
              TextField(
                controller: _search,
                onChanged: _onSearch,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  hintText: tr('Search name, username or email'),
                ),
              ),
              for (final u in _results)
                ListTile(
                  leading: AppAvatar(name: u.name, imagePath: u.avatar, size: 32),
                  title: Text(u.name),
                  subtitle: Text('@${u.userName}'),
                  onTap: () => setState(() {
                    _user = u;
                    _results = const [];
                    _search.clear();
                  }),
                ),
            ],
          ],
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: InputDecoration(labelText: tr('Notification type')),
            items: [for (final (v, l) in broadcastTypes) DropdownMenuItem(value: v, child: Text(tr(l)))],
            onChanged: (v) => setState(() => _type = v ?? _type),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _message,
            minLines: 3,
            maxLines: 6,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: tr('Message'), alignLabelWithHint: true, counterText: '$length/500'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 16),
          LoadingButton(label: tr('Send notification'), loading: _sending, onPressed: _canSend ? _send : null),
        ]),
      ),
    );
  }
}
