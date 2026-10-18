import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../data/profile_repository_impl.dart';
import '../domain/profile.dart';

/// Members blocked in this session — post cards hide their content at once,
/// before any list is refetched (the server filters them from then on).
class HiddenAuthorsController extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(currentUserProvider); // reset on sign-out / account switch
    return const {};
  }

  void hide(String userId) => state = {...state, userId};
  void show(String userId) => state = {...state}..remove(userId);
}

final hiddenAuthorsProvider =
    NotifierProvider<HiddenAuthorsController, Set<String>>(HiddenAuthorsController.new);

/// Confirms, blocks [userId] and hides their posts. Returns true when blocked.
Future<bool> blockMember(BuildContext context, {required String userId, required String name}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final ok = await confirmAction(
    context,
    title: tr('Block $name?'),
    message: tr("You won't see their posts or comments any more. You can unblock them in Profile › Blocked users."),
    confirmLabel: tr('Block'),
    destructive: true,
  );
  if (!ok || !context.mounted) return false;
  try {
    await container.read(profileRepositoryProvider).blockMember(userId);
    container.read(hiddenAuthorsProvider.notifier).hide(userId);
    if (context.mounted) context.showSnack(tr('Member blocked.'));
    return true;
  } on ApiException catch (e) {
    if (context.mounted) context.showSnack(e.message, error: true);
    return false;
  }
}

final blockedMembersProvider = FutureProvider.autoDispose<List<BlockedMember>>(
  (ref) => ref.watch(profileRepositoryProvider).blockedMembers(),
);

class BlockedUsersScreen extends ConsumerWidget {
  const BlockedUsersScreen({super.key});

  Future<void> _unblock(BuildContext context, WidgetRef ref, BlockedMember m) async {
    try {
      await ref.read(profileRepositoryProvider).unblockMember(m.id);
      ref.read(hiddenAuthorsProvider.notifier).show(m.id);
      ref.invalidate(blockedMembersProvider);
      if (context.mounted) context.showSnack(tr('Member unblocked.'));
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked = ref.watch(blockedMembersProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Blocked users'))),
      body: SafeArea(
        child: blocked.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ErrorView(
            message: AsyncSection.errorMessage(e),
            onRetry: () => ref.invalidate(blockedMembersProvider),
          ),
          data: (list) => list.isEmpty
              ? Center(child: Text(tr("You haven't blocked anyone.")))
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final m = list[i];
                    return ListTile(
                      leading: AppAvatar(name: m.displayName, imagePath: m.avatar),
                      title: Text(m.displayName),
                      subtitle: Text('@${m.userName}'),
                      trailing: OutlinedButton(
                        onPressed: () => _unblock(context, ref, m),
                        child: Text(tr('Unblock')),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

/// Permanently deletes the signed-in account after the user types DELETE,
/// then ends the local session (the router returns to login).
Future<void> deleteAccountFlow(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => const _DeleteAccountDialog(),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await ref.read(profileRepositoryProvider).deleteAccount();
    if (context.mounted) context.showSnack(tr('Your account has been deleted.'));
    await ref.read(authControllerProvider.notifier).logout();
  } on ApiException catch (e) {
    if (context.mounted) context.showSnack(e.message, error: true);
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(tr('Delete account?')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('This permanently deletes your account, profile, posts, comments, communities and listings you created. This cannot be undone.')),
          const SizedBox(height: 16),
          TextField(
            controller: _text,
            autofocus: true,
            autocorrect: false,
            decoration: InputDecoration(labelText: tr('Type DELETE to confirm')),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
          onPressed: _text.text.trim() == 'DELETE' ? () => Navigator.of(context).pop(true) : null,
          child: Text(tr('Delete')),
        ),
      ],
    );
  }
}
