import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/reference/reference_data.dart';
import '../../../core/widgets/form_fields.dart';
import '../data/student_connect_repository.dart';
import 'student_connect_controllers.dart';
import 'student_forms.dart';

/// Advanced Discover filters — country, study level, status, language,
/// guidance area and availability (the web Discover filter panel).
class DiscoverFilterSheet extends ConsumerStatefulWidget {
  const DiscoverFilterSheet({super.key});

  @override
  ConsumerState<DiscoverFilterSheet> createState() => _DiscoverFilterSheetState();
}

class _DiscoverFilterSheetState extends ConsumerState<DiscoverFilterSheet> {
  RefItem? _country;
  late final _language = TextEditingController(text: ref.read(studentSearchProvider).filters['language']);

  StudentSearchController get _q => ref.read(studentSearchProvider.notifier);

  @override
  void dispose() {
    _language.dispose();
    super.dispose();
  }

  Widget _section(String title, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr(title), style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          child,
        ]),
      );

  Widget _single(String key, List<(String, String)> options, Map<String, String> f) => Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final (v, l) in options)
            ChoiceChip(
              label: Text(l),
              selected: f[key] == v,
              onSelected: (on) => _q.setFilter(key, on ? v : null),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(studentSearchProvider).filters;
    final areas = ref.watch(studentConfigProvider).value?.guidanceGroups.values.expand((a) => a).toList() ?? const [];
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (context, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Row(children: [
              Expanded(child: Text(tr('Filters'), style: Theme.of(context).textTheme.titleLarge)),
              TextButton(
                onPressed: () {
                  _q.clearFilters();
                  _language.clear();
                  setState(() => _country = null);
                },
                child: Text(tr('Clear filters')),
              ),
            ]),
            const SizedBox(height: 8),
            _section(
              'Country',
              LocationFields(
                country: _country,
                state: null,
                city: null,
                requireCountry: false,
                showDivisions: false,
                onChanged: (c, _, _) {
                  setState(() => _country = c);
                  _q.setFilter('countryId', c?.id);
                },
              ),
            ),
            _section('Study level', _single('studyLevel', [
              for (final l in StudentProfileFormScreen.studyLevels) (l, tr(l)),
            ], f)),
            _section('Status', _single('graduateStatus', [
              ('current_student', tr('Current student')),
              ('graduate', tr('Graduate')),
            ], f)),
            _section('Availability', _single('availability', [
              ('available', tr('Available')),
              ('busy', tr('Busy')),
              ('unavailable', tr('Unavailable')),
            ], f)),
            if (areas.isNotEmpty)
              _section('Can help with', _single('guidanceArea', [
                for (final a in areas) (a, StudentProfile.areaLabel(a)),
              ], f)),
            _section(
              'Language',
              TextField(
                controller: _language,
                decoration: InputDecoration(hintText: tr('e.g. Tamil'), isDense: true),
                onSubmitted: (v) => _q.setFilter('language', v.trim()),
                onChanged: (v) {
                  if (v.trim().isEmpty) _q.setFilter('language', null);
                },
              ),
            ),
            FilledButton(
              onPressed: () {
                _q.setFilter('language', _language.text.trim());
                Navigator.of(context).pop();
              },
              child: Text(tr('Show results')),
            ),
          ],
        ),
      ),
    );
  }
}
