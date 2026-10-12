import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/reference/reference_data.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../../../core/widgets/form_fields.dart';
import '../../../../core/widgets/form_scaffold.dart';
import '../../../../core/widgets/loading_button.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../community/domain/entities/community.dart';
import '../../domain/listing.dart';
import '../listing_controllers.dart';
import 'form_helpers.dart';

/// Create (or edit [existing]) an event — the web event form's rules: a
/// future date, an address for in-person events and a link for online ones.
class EventFormScreen extends ConsumerStatefulWidget {
  const EventFormScreen({super.key, this.existing});

  final Event? existing;

  /// Common choices; the backend accepts any IANA zone.
  static const timezones = [
    'Asia/Kolkata', 'Asia/Colombo', 'Asia/Singapore', 'Asia/Kuala_Lumpur', 'Asia/Dubai', //
    'Europe/London', 'Europe/Paris', 'America/New_York', 'America/Toronto', 'America/Los_Angeles',
    'Australia/Sydney', 'Pacific/Auckland', 'Africa/Johannesburg',
  ];

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _t = <String, TextEditingController>{};
  late String? _category = widget.existing?.category;
  late String _mode = widget.existing?.mode ?? 'Offline';
  late String _timezone = widget.existing?.timezone ?? 'Asia/Kolkata';
  late String _visibility = widget.existing?.visibilityType ?? 'COUNTRY';
  late DateTime? _date = widget.existing?.eventDate;
  late String? _start = widget.existing?.eventTime;
  late String? _end = widget.existing?.eventEndTime;
  RefItem? _country, _state, _city;
  PickedImage? _image;
  bool _saving = false;
  String? _error;

  static const _textFields = ['title', 'description', 'venue', 'address', 'pincode', 'locationLink', 'bookingUrl'];

  bool get _inPerson => _mode != 'Online';
  bool get _online => _mode != 'Offline';

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final initial = {
      'title': e?.title,
      'description': e?.description,
      'venue': e?.venue,
      'address': e?.address,
      'pincode': e?.pincode,
      'locationLink': e?.locationLink,
      'bookingUrl': e?.bookingUrl,
    };
    for (final f in _textFields) {
      _t[f] = TextEditingController(text: initial[f] ?? '');
    }
    final user = ref.read(currentUserProvider);
    final cId = e?.countryId ?? user?.countryId;
    if (cId != null) _country = RefItem('$cId', e?.country ?? user?.country ?? '');
    if (e?.stateId != null) _state = RefItem('${e!.stateId}', '');
    if (e?.cityId != null) _city = RefItem('${e!.cityId}', '');
  }

  @override
  void dispose() {
    for (final c in _t.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _v(String k) => _t[k]!.text.trim();

  Future<void> _pickCategory() async {
    try {
      final cats = await ref.read(listingCategoriesProvider(ListingKind.events).future);
      if (!mounted) return;
      final c = await showSearchPicker<ListingCategory>(context, title: tr('Category'), items: cats, label: (c) => c.name);
      if (c != null) setState(() => _category = c.name);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    if (_end != null && _end == _start) return setState(() => _error = 'Start time and end time cannot be the same.');
    if (_visibility == 'COUNTRY' && _country == null) return setState(() => _error = 'Choose a country, or make the event worldwide.');
    setState(() {
      _saving = true;
      _error = null;
    });
    String orEmpty(String k) => _v(k);
    final fields = <String, Object?>{
      'title': _v('title'),
      'description': _v('description'),
      'eventCategory': _category,
      'eventDate': DateFormat('yyyy-MM-dd').format(_date!),
      'eventTime': _start,
      'eventEndTime': _end ?? '',
      // Always sent: the backend resets omitted ones to defaults on update.
      'timezone': _timezone,
      'eventMode': _mode,
      'visibilityType': _visibility,
      'location': _inPerson ? orEmpty('venue') : '',
      'address': _inPerson ? orEmpty('address') : '',
      'pincode': _inPerson ? orEmpty('pincode') : '',
      'locationLink': _online ? (normaliseUrl(_v('locationLink')) ?? '') : '',
      'bookingUrl': normaliseUrl(_v('bookingUrl')) ?? '',
      'countryId': _country?.intId,
      'country': _country?.name,
      if (_inPerson) ...{'stateId': _state?.intId, 'cityId': _city?.intId},
    };
    final error = await submitListing(
      context,
      ref,
      kind: ListingKind.events,
      fields: fields,
      id: widget.existing?.id,
      files: {if (_image != null) 'images': [_image!]},
    );
    if (mounted) {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  Widget _field(String key, String label,
      {int lines = 1, int? max, TextInputType? keyboard, String? Function(String?)? validator, bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: _t[key],
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 4,
        maxLength: max,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: required ? '${tr(label)} *' : tr(label), counterText: '', alignLabelWithHint: lines > 1),
        validator: validator ?? (required ? (v) => requiredText(v, label) : null),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    final now = DateTime.now();
    return FormScaffold(
      title: editing ? 'Edit event' : 'Create an event',
      children: [
        if (widget.existing?.status == 'NEEDS_INFO' || widget.existing?.status == 'REJECTED')
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InfoBanner(message: tr('Admin note: ${widget.existing!.rejectionReason ?? ''}'), icon: Icons.help_outline),
          ),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SingleImagePicker(
                label: tr('Event image'),
                existingPath: widget.existing?.images.firstOrNull,
                picked: _image,
                onPicked: (p) => setState(() => _image = p),
                icon: Icons.event_outlined,
              ),
              const SizedBox(height: 12),
              _field('title', 'Event title', required: true, max: 100, validator: (v) => requiredText(v, 'Title', min: 3)),
              PickerField(label: tr('Category'), value: _category, required: true, onTap: _pickCategory),
              const SizedBox(height: 12),
              _field('description', 'Description', lines: 4, max: 1000, required: true,
                  validator: (v) => requiredText(v, 'Description', min: 10)),
              const FormSectionTitle('When'),
              DateField(
                label: tr('Date'),
                value: _date,
                required: true,
                firstDate: editing ? DateTime(now.year - 1) : DateTime(now.year, now.month, now.day),
                onChanged: (d) => setState(() => _date = d),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: TimeField(label: tr('Starts'), value: _start, required: true, onChanged: (v) => setState(() => _start = v))),
                const SizedBox(width: 12),
                Expanded(child: TimeField(label: tr('Ends'), value: _end, onChanged: (v) => setState(() => _end = v))),
              ]),
              const SizedBox(height: 12),
              PickerField(
                label: tr('Time zone'),
                value: _timezone,
                onTap: () async {
                  final tz = await showSearchPicker<String>(
                    context,
                    title: tr('Time zone'),
                    items: EventFormScreen.timezones,
                    label: (s) => s.replaceAll('_', ' '),
                  );
                  if (tz != null) setState(() => _timezone = tz);
                },
              ),
              const FormSectionTitle('Where'),
              ChoiceRow<String>(
                options: const [('Offline', 'In person'), ('Online', 'Online'), ('Hybrid', 'Hybrid')],
                value: _mode,
                onChanged: (v) => setState(() => _mode = v),
              ),
              const SizedBox(height: 12),
              if (_inPerson) ...[
                _field('venue', 'Venue name', max: 150),
                _field('address', 'Address', lines: 2, max: 200, required: true,
                    validator: (v) => requiredText(v, 'Address', min: 3)),
                _field('pincode', 'Postcode / PIN', max: 12),
              ],
              if (_online)
                _field('locationLink', 'Meeting / stream link', keyboard: TextInputType.url, required: true,
                    validator: (v) => requiredText(v, 'Link') ?? optionalUrl(v)),
              LocationFields(
                country: _country,
                state: _state,
                city: _city,
                showDivisions: _inPerson,
                requireCountry: _visibility == 'COUNTRY',
                onChanged: (c, s, ci) => setState(() {
                  _country = c;
                  _state = s;
                  _city = ci;
                }),
              ),
              const SizedBox(height: 12),
              ChoiceRow<String>(
                label: tr('Who can see this event?'),
                options: const [('COUNTRY', 'My country'), ('WORLDWIDE', 'Worldwide')],
                value: _visibility,
                onChanged: (v) => setState(() => _visibility = v),
              ),
              const FormSectionTitle('Tickets'),
              _field('bookingUrl', 'Booking / registration link', keyboard: TextInputType.url, validator: optionalUrl),
            ],
          ),
        ),
        if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(message: _error!)],
        const SizedBox(height: 20),
        LoadingButton(label: editing ? 'Save changes' : 'Submit for review', loading: _saving, onPressed: _submit),
      ],
    );
  }
}
