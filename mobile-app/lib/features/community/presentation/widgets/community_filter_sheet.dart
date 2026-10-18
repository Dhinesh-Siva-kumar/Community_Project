import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/reference/reference_data.dart';
import '../../../../core/widgets/form_fields.dart';
import '../controllers/community_controllers.dart';

/// Sort (newest / trending by members / most posts / name), visibility and
/// location filters for the Community tab — the web list's filter panel.
class CommunityFilterSheet extends ConsumerStatefulWidget {
  const CommunityFilterSheet({super.key});

  @override
  ConsumerState<CommunityFilterSheet> createState() => _CommunityFilterSheetState();
}

class _CommunityFilterSheetState extends ConsumerState<CommunityFilterSheet> {
  RefItem? _country, _state, _city;

  CommunityQueryController get _q => ref.read(communityQueryProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(communityQueryProvider).filters;
    Widget section(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(title), style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            child,
          ]),
        );
    Widget chips(String key, List<(String, String)> options, {String? fallback}) => Wrap(spacing: 8, runSpacing: 6, children: [
          for (final (v, l) in options)
            ChoiceChip(
              label: Text(tr(l)),
              selected: (f[key] ?? fallback) == v,
              onSelected: (on) => _q.setFilter(key, on && v != fallback ? v : null),
            ),
        ]);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(tr('Filters'), style: Theme.of(context).textTheme.titleLarge)),
            TextButton(
              onPressed: () {
                _q.clearFilters();
                setState(() => _country = _state = _city = null);
              },
              child: Text(tr('Clear filters')),
            ),
          ]),
          section('Sort by', chips('sortBy', const [
            ('joined', 'Newest'),
            ('members', 'Trending'),
            ('posts', 'Most posts'),
            ('name', 'Name'),
          ], fallback: 'joined')),
          section('Visibility', chips('visibility', const [('global', 'Global'), ('private', 'Private')])),
          section(
            'Location',
            LocationFields(
              country: _country,
              state: _state,
              city: _city,
              requireCountry: false,
              onChanged: (c, s, ci) {
                setState(() {
                  _country = c;
                  _state = s;
                  _city = ci;
                });
                _q
                  ..setFilter('countryIds', c?.id)
                  ..setFilter('stateId', s?.id)
                  ..setFilter('cityId', ci?.id);
              },
            ),
          ),
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Show results'))),
        ]),
      ),
    );
  }
}
