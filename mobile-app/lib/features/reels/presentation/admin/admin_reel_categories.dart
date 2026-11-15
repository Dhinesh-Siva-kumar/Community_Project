import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/widgets/async_section.dart';
import '../../data/admin_reels_repository.dart';

final adminReelCategoriesProvider = FutureProvider.autoDispose<List<AdminReelCategory>>(
  (ref) => ref.watch(adminReelsRepositoryProvider).categories(),
);

/// Reel categories: add, rename, switch on/off and drag to reorder (the
/// order members see when picking one).
class AdminReelCategoriesTab extends ConsumerStatefulWidget {
  const AdminReelCategoriesTab({super.key});

  @override
  ConsumerState<AdminReelCategoriesTab> createState() => _AdminReelCategoriesTabState();
}

class _AdminReelCategoriesTabState extends ConsumerState<AdminReelCategoriesTab> {
  /// Local copy while reordering, so the list doesn't jump back mid-save.
  List<AdminReelCategory>? _order;
  bool _saving = false;

  AdminReelsRepository get _repo => ref.read(adminReelsRepositoryProvider);

  Future<void> _guard(Future<void> Function() action, {String? done}) async {
    setState(() => _saving = true);
    try {
      await action();
      if (done != null && mounted) context.showSnack(done);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      ref.invalidate(adminReelCategoriesProvider);
      if (mounted) {
        setState(() {
          _saving = false;
          _order = null;
        });
      }
    }
  }

  Future<String?> _askName({String? initial, required String title, required String action}) =>
      showDialog<String>(context: context, builder: (_) => _NameDialog(initial: initial, title: title, action: action));

  Future<void> _add() async {
    final name = await _askName(title: tr('New category'), action: tr('Add'));
    if (name == null) return;
    await _guard(() => _repo.createCategory(name), done: tr('Category added'));
  }

  Future<void> _rename(AdminReelCategory c) async {
    final name = await _askName(initial: c.name, title: tr('Rename category'), action: tr('Save'));
    if (name == null || name == c.name) return;
    await _guard(() => _repo.updateCategory(c.id, name: name), done: tr('Category renamed'));
  }

  Future<void> _reorder(List<AdminReelCategory> list, int from, int to) async {
    final next = [...list];
    final moved = next.removeAt(from);
    next.insert(to, moved);
    setState(() => _order = next);
    await _guard(() async {
      // Only write the rows whose position changed.
      for (var i = 0; i < next.length; i++) {
        if (next[i].sortOrder != i) await _repo.updateCategory(next[i].id, sortOrder: i);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(adminReelCategoriesProvider);
    final theme = Theme.of(context);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-category',
        onPressed: _saving ? null : _add,
        icon: const Icon(Icons.add),
        label: Text(tr('Add category')),
      ),
      body: AsyncSection<List<AdminReelCategory>>(
        value: categories,
        onRetry: () => ref.invalidate(adminReelCategoriesProvider),
        data: (loaded) {
          final list = _order ?? loaded;
          if (list.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: EmptyHint(message: tr('No categories yet.'), icon: Icons.category_outlined),
            );
          }
          return Column(children: [
            if (_saving) const LinearProgressIndicator(minHeight: 2),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                tr('Drag to change the order members see. Switched-off categories are hidden from members.'),
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            Expanded(
              child: ReorderableListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                itemCount: list.length,
                // onReorderItem already adjusts [to] for the removed item.
                onReorderItem: _saving ? (_, _) {} : (from, to) => _reorder(list, from, to),
                itemBuilder: (_, i) {
                  final c = list[i];
                  return Card(
                    key: ValueKey(c.id),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: ReorderableDragStartListener(
                        index: i,
                        child: Semantics(label: tr('Drag to reorder'), child: const Icon(Icons.drag_indicator)),
                      ),
                      title: Text(
                        c.name,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: c.isActive ? null : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      subtitle: Text(
                        '${tr('{n} published reels').replaceAll('{n}', '${c.reelCount}')}${c.isActive ? '' : ' · ${tr('Off')}'}',
                      ),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(tooltip: tr('Rename'), onPressed: _saving ? null : () => _rename(c), icon: const Icon(Icons.edit_outlined)),
                        Switch(
                          value: c.isActive,
                          onChanged: _saving ? null : (on) => _guard(() => _repo.updateCategory(c.id, isActive: on)),
                        ),
                      ]),
                    ),
                  );
                },
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.action, this.initial});

  final String title, action;
  final String? initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial ?? '');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    if (_form.currentState!.validate()) Navigator.of(context).pop(_name.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: Form(
          key: _form,
          child: TextFormField(
            controller: _name,
            autofocus: true,
            maxLength: 80,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: tr('Name')),
            validator: (v) => (v ?? '').trim().isEmpty ? tr('Required') : null,
            onFieldSubmitted: (_) => _submit(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Cancel'))),
          FilledButton(onPressed: _submit, child: Text(widget.action)),
        ],
      );
}
