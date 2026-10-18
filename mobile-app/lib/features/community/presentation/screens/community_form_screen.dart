import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/reference/reference_data.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../../../core/widgets/form_fields.dart';
import '../../../../core/widgets/form_scaffold.dart';
import '../../../../core/widgets/loading_button.dart';
import '../../../../core/widgets/network_image_box.dart';
import '../../../../core/widgets/reason_dialog.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../listings/presentation/forms/form_helpers.dart';
import '../../data/repositories/community_repository_impl.dart';
import '../../domain/entities/community.dart';
import '../../domain/repositories/community_repository.dart';
import 'create_post_screen.dart';

/// Create (or, with [existing], edit) a community — same fields and rules as
/// the web community form. New communities wait for admin approval.
class CommunityFormScreen extends ConsumerStatefulWidget {
  const CommunityFormScreen({super.key, this.existing, this.admin = false});

  final Community? existing;

  /// Admin console: Hub / default / modes, auto-approved on create.
  final bool admin;

  @override
  ConsumerState<CommunityFormScreen> createState() => _CommunityFormScreenState();
}

class _CommunityFormScreenState extends ConsumerState<CommunityFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _description = TextEditingController(text: widget.existing?.description);
  final _rules = <TextEditingController>[];
  late bool _private = widget.existing?.isPrivate ?? true;
  late Set<int> _categories = {...?widget.existing?.interestIds};
  late bool _noCategory = widget.existing != null && widget.existing!.interestIds.isEmpty;
  RefItem? _country;
  late bool _hub = widget.existing?.isHub ?? false;
  late bool _default = widget.existing?.isDefault ?? false;
  late final Set<String> _modes = {
    ...?(widget.existing?.modes.isNotEmpty ?? false ? widget.existing!.modes : null),
    if (widget.existing == null || widget.existing!.modes.isEmpty) ...(widget.admin ? ['HELP'] : ['ENQUIRE']),
  };
  PickedImage? _newImage;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    for (final r in c?.rules ?? const <String>[]) {
      _rules.add(TextEditingController(text: r));
    }
    if (c?.countryId != null) {
      _country = RefItem('${c!.countryId}', c.country ?? '');
    } else {
      final user = ref.read(currentUserProvider);
      if (user?.countryId != null) _country = RefItem('${user!.countryId}', user.country ?? '');
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    for (final r in _rules) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage() async {
    final f = await ref.read(imagePickerProvider).pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (mounted) setState(() => _newImage = PickedImage(name: f.name, bytes: bytes));
  }

  Future<void> _pickCategories() async {
    final all = await ref.read(interestsProvider.future);
    if (!mounted) return;
    final picked = await showDialog<(Set<int>, bool)>(
      context: context,
      builder: (_) => _CategoryDialog(all: all, selected: _categories, noCategory: _noCategory),
    );
    if (picked != null) {
      setState(() {
        _categories = picked.$1;
        _noCategory = picked.$2;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    final hasImage = _newImage != null || (widget.existing?.image?.isNotEmpty ?? false);
    if (!hasImage && !_hub) return setState(() => _error = tr('Please add a community image.'));
    if (!_hub && _categories.isEmpty && !_noCategory) {
      return setState(() => _error = tr('Pick up to 3 categories, or “No category”.'));
    }
    if (_modes.isEmpty) return setState(() => _error = tr('Pick at least one community mode.'));
    if (!_editing && !widget.admin) {
      final ok = await confirmAction(
        context,
        title: tr('Create this community?'),
        message: tr('Please make sure it is a genuine community. An admin reviews it before it goes live.'),
        confirmLabel: tr('Create'),
      );
      if (!ok) return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      var image = widget.existing?.image;
      if (_newImage != null) {
        image = await ref.read(referenceRepositoryProvider).uploadImage(
              folder: 'communities',
              filename: _newImage!.name,
              bytes: _newImage!.bytes,
              subtype: _newImage!.subtype,
            );
      }
      final input = CommunityInput(
        name: _name.text,
        description: _description.text,
        image: image,
        interestIds: _noCategory ? const [] : _categories.toList(),
        country: _country!.name,
        countryId: _country!.intId!,
        isPrivate: _private,
        rules: [for (final r in _rules) r.text],
        modes: widget.admin
            ? ['HELP', 'EMERGENCY', 'ENQUIRE'].where(_modes.contains).toList()
            : (widget.existing?.modes.isNotEmpty ?? false ? widget.existing!.modes : const ['ENQUIRE']),
        isHub: widget.admin && _hub,
        isDefault: widget.admin && (_hub || _default),
      );
      final repo = ref.read(communityRepositoryProvider);
      _editing ? await repo.updateCommunity(widget.existing!.id, input) : await repo.createCommunity(input);
      if (mounted) context.pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.fieldErrors.values.firstOrNull ?? e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final interests = ref.watch(interestsProvider).value ?? const <RefItem>[];
    final categoryText = _noCategory
        ? 'No category'
        : [for (final i in interests) if (_categories.contains(i.intId)) i.name].join(', ');

    return FormScaffold(
      title: _editing ? 'Edit community' : 'New community',
      children: [
        if (widget.existing?.needsInfo ?? false) ...[
          InfoBanner(message: tr('Admin asked for changes: ${widget.existing!.rejectionReason ?? ''}'), icon: Icons.help_outline),
          const SizedBox(height: 12),
        ],
        Center(
          child: InkWell(
            onTap: _saving ? null : _pickImage,
            borderRadius: BorderRadius.circular(16),
            child: _newImage != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.memory(_newImage!.bytes, width: 120, height: 120, fit: BoxFit.cover),
                  )
                : NetworkImageBox(
                    path: widget.existing?.image,
                    width: 120,
                    height: 120,
                    borderRadius: BorderRadius.circular(16),
                    fallbackIcon: Icons.add_photo_alternate_outlined,
                  ),
          ),
        ),
        Center(child: TextButton(onPressed: _saving ? null : _pickImage, child: Text(tr('Choose image *')))),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                maxLength: 150,
                decoration: InputDecoration(labelText: tr('Community name *')),
                validator: (v) => (v ?? '').trim().length < 3 ? 'At least 3 characters' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _description,
                maxLength: 2000,
                minLines: 3,
                maxLines: 6,
                decoration: InputDecoration(labelText: tr('Description *'), alignLabelWithHint: true),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Description is required' : null,
              ),
              const SizedBox(height: 8),
              if (widget.admin) ...[
                ChoiceRow<bool>(
                  label: 'Community type',
                  options: const [(false, 'Individual'), (true, 'Hub')],
                  value: _hub,
                  onChanged: (v) => setState(() {
                    _hub = v;
                    if (v) {
                      // A country Hub is private, default and covers every mode.
                      _private = true;
                      _default = true;
                      _categories = {};
                      _noCategory = false;
                      _modes.addAll(['HELP', 'EMERGENCY', 'ENQUIRE']);
                    }
                  }),
                ),
                const SizedBox(height: 12),
              ],
              if (!_hub)
                PickerField(label: tr('Categories (up to 3)'), value: categoryText, required: true, onTap: _pickCategories),
              const SizedBox(height: 12),
              LocationFields(
                country: _country,
                state: null,
                city: null,
                showDivisions: false,
                onChanged: (c, _, _) => setState(() => _country = c),
              ),
              const FormSectionTitle('Visibility'),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, label: Text(tr('Private')), icon: const Icon(Icons.lock_outline)),
                  ButtonSegment(value: false, label: Text(tr('Global')), icon: const Icon(Icons.public)),
                ],
                selected: {_private},
                onSelectionChanged: _hub ? null : (s) => setState(() => _private = s.first),
              ),
              if (widget.admin) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Default community')),
                  subtitle: Text(tr('Members join automatically')),
                  value: _hub || _default,
                  onChanged: _hub ? null : (v) => setState(() => _default = v),
                ),
                FormSectionTitle(tr('Community modes')),
                Wrap(spacing: 8, children: [
                  for (final (m, l) in const [('HELP', 'Help'), ('EMERGENCY', 'Emergency'), ('ENQUIRE', 'Enquiry')])
                    FilterChip(
                      label: Text(tr(l)),
                      selected: _modes.contains(m),
                      onSelected: _hub ? null : (on) => setState(() => on ? _modes.add(m) : _modes.remove(m)),
                    ),
                ]),
              ],
              const SizedBox(height: 4),
              Text(
                _private ? 'Visible to members in your country.' : 'Visible to everyone, worldwide.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const FormSectionTitle('Community rules'),
              for (final (i, r) in _rules.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextFormField(
                    controller: r,
                    maxLength: 500,
                    decoration: InputDecoration(
                      labelText: tr('Rule ${i + 1}'),
                      counterText: '',
                      suffixIcon: IconButton(
                        tooltip: tr('Remove rule'),
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _rules.removeAt(i).dispose()),
                      ),
                    ),
                  ),
                ),
              if (_rules.length < 20)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _rules.add(TextEditingController())),
                    icon: const Icon(Icons.add),
                    label: Text(tr('Add rule')),
                  ),
                ),
            ],
          ),
        ),
        if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(message: _error!)],
        const SizedBox(height: 20),
        LoadingButton(label: _editing ? 'Save changes' : 'Create community', loading: _saving, onPressed: _submit),
      ],
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({required this.all, required this.selected, required this.noCategory});

  final List<RefItem> all;
  final Set<int> selected;
  final bool noCategory;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final _sel = {...widget.selected};
  late bool _none = widget.noCategory;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('Categories')),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            CheckboxListTile(
              value: _none,
              title: Text(tr('No category')),
              onChanged: (v) => setState(() {
                _none = v ?? false;
                if (_none) _sel.clear();
              }),
            ),
            for (final c in widget.all)
              CheckboxListTile(
                value: _sel.contains(c.intId),
                title: Text(c.name),
                onChanged: (v) => setState(() {
                  if (v == true && _sel.length < 3) {
                    _sel.add(c.intId!);
                    _none = false;
                  } else if (v == false) {
                    _sel.remove(c.intId);
                  }
                }),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
          onPressed: () => Navigator.of(context).pop((_sel, _none)),
          child: Text(tr('Done')),
        ),
      ],
    );
  }
}
