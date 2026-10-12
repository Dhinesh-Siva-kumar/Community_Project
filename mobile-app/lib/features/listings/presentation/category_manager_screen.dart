import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../data/listings_repository_impl.dart';
import '../domain/listing.dart';
import 'listing_controllers.dart';

final allCategoriesProvider = FutureProvider.autoDispose.family<List<ListingCategory>, ListingKind>(
  (ref, kind) => ref.watch(listingsRepositoryProvider).categories(kind, activeOnly: false),
);

/// Admin: business / event categories — add, rename, reorder, disable
/// (hidden from pickers), mark critical (business) and delete (business).
class CategoryManagerScreen extends ConsumerWidget {
  const CategoryManagerScreen({super.key, required this.kind});

  final ListingKind kind;

  bool get _business => kind == ListingKind.business;

  Future<void> _save(BuildContext context, WidgetRef ref, Map<String, Object?> body, {String? id}) async {
    try {
      await ref.read(listingsRepositoryProvider).saveCategory(kind, body, id: id);
      ref
        ..invalidate(allCategoriesProvider(kind))
        ..invalidate(listingCategoriesProvider(kind));
      if (context.mounted) context.showSnack(tr('Saved'));
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.fieldErrors.values.firstOrNull ?? e.message, error: true);
    }
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, [ListingCategory? c]) async {
    final body = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (_) => _CategoryDialog(existing: c, showCritical: _business),
    );
    if (body != null && context.mounted) await _save(context, ref, body, id: c?.id);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, ListingCategory c) async {
    final ok = await confirmAction(
      context,
      title: '${tr('Delete')} ${c.name}?',
      message: c.count > 0
          ? tr('This category is in use. Disable it instead to hide it from new listings.')
          : tr('This cannot be undone.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(listingsRepositoryProvider).deleteCategory(kind, c.id);
      ref.invalidate(allCategoriesProvider(kind));
      if (context.mounted) context.showSnack(tr('Deleted'));
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(allCategoriesProvider(kind));
    return Scaffold(
      appBar: AppBar(title: Text(tr(_business ? 'Business categories' : 'Event categories'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref),
        icon: const Icon(Icons.add),
        label: Text(tr('Add category')),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(allCategoriesProvider(kind).future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              AsyncSection<List<ListingCategory>>(
                value: cats,
                onRetry: () => ref.invalidate(allCategoriesProvider(kind)),
                data: (list) => list.isEmpty
                    ? EmptyHint(message: tr('No categories yet.'), icon: Icons.category_outlined)
                    : Column(children: [
                        for (final c in list)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              onTap: () => _edit(context, ref, c),
                              title: Text(c.name, style: TextStyle(color: c.isActive ? null : Theme.of(context).disabledColor)),
                              subtitle: Text([
                                '${c.count} ${tr(_business ? 'businesses' : 'events')}',
                                '${tr('Order')} ${c.displayOrder}',
                                if (c.isCritical) tr('Critical'),
                                if (!c.isActive) tr('Disabled'),
                              ].join(' · ')),
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                Switch(
                                  value: c.isActive,
                                  onChanged: (v) => _save(context, ref, {'isActive': v}, id: c.id),
                                ),
                                if (_business)
                                  IconButton(
                                    tooltip: tr('Delete'),
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () => _delete(context, ref, c),
                                  ),
                              ]),
                            ),
                          ),
                      ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({this.existing, required this.showCritical});

  final ListingCategory? existing;
  final bool showCritical;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _description = TextEditingController(text: widget.existing?.description);
  late final _order = TextEditingController(text: '${widget.existing?.displayOrder ?? 0}');
  late bool _active = widget.existing?.isActive ?? true;
  late bool _critical = widget.existing?.isCritical ?? false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _order.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.length < 2) return setState(() => _error = tr('At least 2 characters'));
    Navigator.of(context).pop(<String, Object?>{
      'name': name,
      if (_description.text.trim().isNotEmpty) 'description': _description.text.trim(),
      'displayOrder': int.tryParse(_order.text.trim()) ?? 0,
      'isActive': _active,
      if (widget.showCritical) 'isCritical': _critical,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr(widget.existing == null ? 'Add category' : 'Edit category')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: _name,
            maxLength: 100,
            decoration: InputDecoration(labelText: tr('Name'), errorText: _error),
          ),
          TextField(
            controller: _description,
            maxLength: 300,
            maxLines: 3,
            minLines: 1,
            decoration: InputDecoration(labelText: tr('Description')),
          ),
          TextField(
            controller: _order,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: tr('Display order'), helperText: tr('Lower shows first')),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Active')),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
          if (widget.showCritical)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Critical service')),
              subtitle: Text(tr('Reviewed first in Approval')),
              value: _critical,
              onChanged: (v) => setState(() => _critical = v),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Cancel'))),
        FilledButton(onPressed: _submit, child: Text(tr('Save'))),
      ],
    );
  }
}
