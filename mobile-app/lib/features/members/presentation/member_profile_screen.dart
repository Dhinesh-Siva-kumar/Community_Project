import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../chat/data/chat_repository.dart';
import '../data/members_repository.dart';

/// A member's public card with a Message button that opens a direct chat.
class MemberProfileScreen extends ConsumerStatefulWidget {
  const MemberProfileScreen({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<MemberProfileScreen> createState() => _MemberProfileScreenState();
}

class _MemberProfileScreenState extends ConsumerState<MemberProfileScreen> {
  bool _starting = false;

  Future<void> _message(Member m) async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final conv = await ref.read(chatRepositoryProvider).start(m.id);
      if (!mounted) return;
      await context.push(AppRoutes.messageThread(conv.id), extra: m.displayName);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final member = ref.watch(memberProvider(widget.userId));
    final me = ref.watch(currentUserProvider)?.id;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(tr('Member'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            AsyncSection<Member>(
              value: member,
              onRetry: () => ref.invalidate(memberProvider(widget.userId)),
              data: (m) => Column(
                children: [
                  Center(child: AppAvatar(name: m.displayName, imagePath: m.avatar, size: 96)),
                  const SizedBox(height: 12),
                  Text(m.displayName, textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
                  Text(
                    '@${m.userName}',
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  if (m.occupation != null) ...[const SizedBox(height: 8), Text(m.occupation!)],
                  if (m.place != null && m.place!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(m.place!, style: theme.textTheme.bodySmall),
                  ],
                  if (m.joinedAt != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      tr('Joined ${DateFormat.yMMMd().format(m.joinedAt!)}'),
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (m.id != me && m.chatAllowed)
                    FilledButton.icon(
                      onPressed: _starting ? null : () => _message(m),
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: Text(tr('Message')),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
