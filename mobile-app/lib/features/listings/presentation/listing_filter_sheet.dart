import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/reference/reference_data.dart';
import '../../../core/widgets/form_fields.dart';
import '../domain/listing.dart';
import 'listing_controllers.dart';

/// Keys the sheet manages (cleared by "Clear filters").
const _sheetKeys = {
  'sortBy', 'postedWithin', 'shiftType', 'visaSponsorship', 'referralAvailable', 'salaryHidden', //
  'visibilityType', 'countryIds', 'country', 'stateId', 'cityId',
  'openNowDay', 'openNowTime', 'hasMenu', 'hasGallery', 'hasWhatsapp', 'hasWebsite',
  'eventCategory', 'eventDateFrom', 'eventDateTo',
};

/// Number of active sheet filters (for the badge on the Filters button).
int activeSheetFilters(ListingKind kind, Map<String, String> filters) => filters.entries
    .where((e) => _sheetKeys.contains(e.key) && e.key != 'openNowTime')
    .where((e) => !(e.key == 'sortBy' && e.value == defaultFilters(kind)['sortBy']))
    .length;

/// Advanced filters per module — the web filter panels in a bottom sheet.
class ListingFilterSheet extends ConsumerStatefulWidget {
  const ListingFilterSheet({super.key, required this.kind});

  final ListingKind kind;

  @override
  ConsumerState<ListingFilterSheet> createState() => _ListingFilterSheetState();
}

class _ListingFilterSheetState extends ConsumerState<ListingFilterSheet> {
  RefItem? _country, _state, _city;

  ListingQueryController get _q => ref.read(listingQueryProvider(widget.kind).notifier);

  Widget _section(String title, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr(title), style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          child,
        ]),
      );

  Widget _single(String key, List<(String, String)> options, Map<String, String> f, {bool clearable = true}) => Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final (v, l) in options)
            ChoiceChip(
              label: Text(tr(l)),
              selected: f[key] == v,
              onSelected: (on) => _q.setFilter(key, on || !clearable ? v : null),
            ),
        ],
      );

  Widget _toggle(String key, String label, Map<String, String> f) => FilterChip(
        label: Text(tr(label)),
        selected: f[key] == 'true',
        onSelected: (on) => _q.setFilter(key, on ? 'true' : null),
      );

  void _setLocation(RefItem? c, RefItem? s, RefItem? ci) {
    setState(() {
      _country = c;
      _state = s;
      _city = ci;
    });
    if (widget.kind == ListingKind.events) {
      _q.setFilter('country', c?.name);
    } else {
      _q.setFilter('countryIds', c?.id);
    }
    _q.setFilter('stateId', s?.id);
    _q.setFilter('cityId', ci?.id);
  }

  void _clear() {
    for (final k in _sheetKeys) {
      _q.setFilter(k, defaultFilters(widget.kind)[k]);
    }
    setState(() => _country = _state = _city = null);
  }

  void _dateRange(String? range) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final f = DateFormat('yyyy-MM-dd');
    final (from, to) = switch (range) {
      'week' => (today, today.add(Duration(days: 7 - today.weekday))),
      'month' => (today, DateTime(today.year, today.month + 1, 0)),
      'next30' => (today, today.add(const Duration(days: 30))),
      _ => (null, null),
    };
    _q.setFilter('eventDateFrom', from == null ? null : f.format(from));
    _q.setFilter('eventDateTo', to == null ? null : f.format(to));
  }

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(listingQueryProvider(widget.kind)).filters;
    final kind = widget.kind;
    final location = _section(
      'Location',
      LocationFields(
        country: _country,
        state: _state,
        city: _city,
        requireCountry: false,
        onChanged: _setLocation,
      ),
    );
    final visibility = _section(
      'Visibility',
      _single('visibilityType', const [('COUNTRY', 'My country'), ('WORLDWIDE', 'Worldwide')], f),
    );

    final children = switch (kind) {
      ListingKind.jobs => [
          _section('Sort by', _single('sortBy', const [
            ('newest', 'Newest'),
            ('oldest', 'Oldest'),
            ('salary_high', 'Salary: high to low'),
            ('salary_low', 'Salary: low to high'),
            ('company_az', 'Company A–Z'),
          ], f, clearable: false)),
          _section('Posted within', _single('postedWithin', const [('1', 'Last 24 hours'), ('7', 'Last 7 days'), ('30', 'Last 30 days')], f)),
          _section('Shift', _single('shiftType', const [('Day', 'Day'), ('Night', 'Night'), ('Rotational', 'Rotational'), ('Flexible', 'Flexible')], f)),
          _section('Visa sponsorship', _single('visaSponsorship', const [('Available', 'Available'), ('Not Available', 'Not available')], f)),
          _section('More', Wrap(spacing: 8, children: [_toggle('referralAvailable', 'Referral available', f)])),
          visibility,
          location,
        ],
      ListingKind.business => [
          _section('Sort by', _single('sortBy', const [('joined', 'Newest'), ('name', 'Name')], f, clearable: false)),
          _section('Features', Wrap(spacing: 8, runSpacing: 6, children: [
            FilterChip(
              label: Text(tr('Open now')),
              selected: f['openNowDay'] != null,
              onSelected: (on) {
                final now = DateTime.now();
                _q.setFilter('openNowDay', on ? const ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'][now.weekday - 1] : null);
                _q.setFilter('openNowTime', on ? DateFormat('HH:mm').format(now) : null);
              },
            ),
            _toggle('hasMenu', 'Has menu', f),
            _toggle('hasGallery', 'Has photos', f),
            _toggle('hasWhatsapp', 'WhatsApp', f),
            _toggle('hasWebsite', 'Website', f),
          ])),
          visibility,
          location,
        ],
      ListingKind.events => [
          _section(
            'Category',
            ref.watch(listingCategoriesProvider(kind)).maybeWhen(
                  data: (cats) => _single('eventCategory', [for (final c in cats) (c.name, c.name)], f),
                  orElse: () => const LinearProgressIndicator(),
                ),
          ),
          _section('When', Wrap(spacing: 8, children: [
            for (final (v, l) in const [('week', 'This week'), ('month', 'This month'), ('next30', 'Next 30 days')])
              ChoiceChip(
                label: Text(tr(l)),
                selected: f['eventDateFrom'] != null && _matchesRange(v, f),
                onSelected: (on) => _dateRange(on ? v : null),
              ),
          ])),
          visibility,
          location,
        ],
    };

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
              TextButton(onPressed: _clear, child: Text(tr('Clear filters'))),
            ]),
            const SizedBox(height: 8),
            ...children,
            FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Show results'))),
          ],
        ),
      ),
    );
  }

  bool _matchesRange(String range, Map<String, String> f) {
    final to = f['eventDateTo'];
    if (to == null) return false;
    final days = DateTime.parse(to).difference(DateTime.parse(f['eventDateFrom']!)).inDays;
    return switch (range) {
      'week' => days < 7,
      'next30' => days == 30,
      _ => days >= 7 && days != 30,
    };
  }
}
