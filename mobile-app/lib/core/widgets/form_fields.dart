import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../network/api_exception.dart';
import '../reference/reference_data.dart';

/// Opens a searchable list and returns the chosen item (null if dismissed).
Future<T?> showSearchPicker<T>(
  BuildContext context, {
  required String title,
  required List<T> items,
  required String Function(T) label,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _PickerSheet<T>(title: title, items: items, label: label),
  );
}

class _PickerSheet<T> extends StatefulWidget {
  const _PickerSheet({required this.title, required this.items, required this.label});

  final String title;
  final List<T> items;
  final String Function(T) label;

  @override
  State<_PickerSheet<T>> createState() => _PickerSheetState<T>();
}

class _PickerSheetState<T> extends State<_PickerSheet<T>> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final i in widget.items)
        if (widget.label(i).toLowerCase().contains(_q.toLowerCase())) i,
    ];
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(tr(widget.title), style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(
                    autofocus: widget.items.length > 12,
                    onChanged: (v) => setState(() => _q = v.trim()),
                    decoration: InputDecoration(hintText: tr('Search'), prefixIcon: const Icon(Icons.search), isDense: true),
                  ),
                ],
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? Center(child: Text(tr('No matches')))
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (_, i) => ListTile(
                        title: Text(widget.label(shown[i])),
                        onTap: () => Navigator.of(context).pop(shown[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A form row that looks like a text field and opens a picker.
class PickerField extends FormField<String> {
  PickerField({
    super.key,
    required String label,
    required String? value,
    required VoidCallback? onTap,
    bool required = false,
    String? helper,
  }) : super(
          initialValue: value,
          validator: required
              ? (_) => (value == null || value.isEmpty)
                  ? (currentLanguage == AppLanguage.ta ? '${tr(label)} தேவை' : '$label is required')
                  : null
              : null,
          builder: (state) => InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              isEmpty: value == null || value.isEmpty,
              decoration: InputDecoration(
                labelText: required ? '${tr(label)} *' : tr(label),
                helperText: helper,
                errorText: state.errorText,
                enabled: onTap != null,
                suffixIcon: const Icon(Icons.arrow_drop_down),
              ),
              child: Text(value ?? ''),
            ),
          ),
        );
}

/// Country → state → city pickers backed by master data. Reports changes
/// through [onChanged]; parents hold the values.
class LocationFields extends ConsumerWidget {
  const LocationFields({
    super.key,
    required this.country,
    required this.state,
    required this.city,
    required this.onChanged,
    this.requireCountry = true,
    this.requireCity = false,
    this.lockCountry = false,
    this.showDivisions = true,
  });

  final RefItem? country, state, city;
  final void Function(RefItem? country, RefItem? state, RefItem? city) onChanged;
  final bool requireCountry, requireCity, lockCountry;

  /// False shows only the country picker.
  final bool showDivisions;

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    String title,
    Future<List<RefItem>> Function() load,
    void Function(RefItem) apply,
  ) async {
    try {
      final items = await load();
      if (!context.mounted) return;
      if (items.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('No ${title.toLowerCase()} options'))));
        return;
      }
      final picked = await showSearchPicker<RefItem>(context, title: title, items: items, label: (i) => i.name);
      if (picked != null) apply(picked);
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        PickerField(
          label: tr('Country'),
          value: country?.name,
          required: requireCountry,
          onTap: lockCountry
              ? null
              : () => _pick(
                    context,
                    ref,
                    'Country',
                    () async => [
                      for (final c in await ref.read(countriesProvider.future)) RefItem('${c.id}', c.name),
                    ],
                    (c) => onChanged(c, null, null),
                  ),
        ),
        if (showDivisions) ...[
        const SizedBox(height: 12),
        PickerField(
          label: tr('State / Region'),
          value: state?.name,
          onTap: country?.intId == null
              ? null
              : () => _pick(context, ref, 'State / Region', () => ref.read(statesProvider(country!.intId!).future),
                  (s) => onChanged(country, s, null)),
        ),
        const SizedBox(height: 12),
        PickerField(
          label: tr('City'),
          value: city?.name,
          required: requireCity,
          onTap: state?.intId == null
              ? null
              : () => _pick(context, ref, 'City', () => ref.read(citiesProvider(state!.intId!).future),
                  (c) => onChanged(country, state, c)),
        ),
        ],
      ],
    );
  }
}

/// Section heading inside long forms.
class FormSectionTitle extends StatelessWidget {
  const FormSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}
