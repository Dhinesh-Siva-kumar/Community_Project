import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

/// List (or edit [existing]) a business — the web business form's fields:
/// category, address, at least one contact method, opening hours, photos.
class BusinessFormScreen extends ConsumerStatefulWidget {
  const BusinessFormScreen({super.key, this.existing});

  final Business? existing;

  @override
  ConsumerState<BusinessFormScreen> createState() => _BusinessFormScreenState();
}

class _BusinessFormScreenState extends ConsumerState<BusinessFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _t = <String, TextEditingController>{};
  ListingCategory? _category;
  RefItem? _country, _state, _city;
  late String _visibility = widget.existing?.visibilityType ?? 'COUNTRY';
  late final Set<String> _days = widget.existing?.hours.keys.toSet() ?? {'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'};
  String _open = '09:00', _close = '18:00';
  bool _allDay = false;
  PickedImage? _logo;
  late List<String> _keptImages = [...?widget.existing?.images];
  List<PickedImage> _newImages = const [];
  late List<String> _keptMenu = [...?widget.existing?.menuImages];
  List<PickedImage> _newMenu = const [];
  bool _saving = false;
  String? _error;

  static const _textFields = ['name', 'description', 'address', 'pincode', 'phone', 'whatsapp', 'email', 'website', 'mapsLink'];

  @override
  void initState() {
    super.initState();
    final b = widget.existing;
    final initial = {
      'name': b?.name,
      'description': b?.description,
      'address': b?.address,
      'pincode': b?.pincode,
      'phone': b?.phone,
      'whatsapp': b?.whatsapp,
      'email': b?.email,
      'website': b?.website,
      'mapsLink': b?.mapsLink,
    };
    for (final f in _textFields) {
      _t[f] = TextEditingController(text: initial[f] ?? '');
    }
    final first = b?.hours.values.firstOrNull;
    if (first != null) {
      _allDay = first.is24h;
      _open = first.open ?? _open;
      _close = first.close ?? _close;
    }
    if (b?.categoryId != null) _category = ListingCategory(id: b!.categoryId!, name: b.categoryName ?? '');
    final user = ref.read(currentUserProvider);
    final cId = b?.countryId ?? user?.countryId;
    if (cId != null) _country = RefItem('$cId', b?.country ?? user?.country ?? '');
    if (b?.stateId != null) _state = RefItem('${b!.stateId}', b.state ?? '');
    if (b?.cityId != null) _city = RefItem('${b!.cityId}', b.city ?? '');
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
      final cats = await ref.read(listingCategoriesProvider(ListingKind.business).future);
      if (!mounted) return;
      final c = await showSearchPicker<ListingCategory>(context, title: tr('Category'), items: cats, label: (c) => c.name);
      if (c != null) setState(() => _category = c);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    if (_v('phone').isEmpty && _v('whatsapp').isEmpty && _v('email').isEmpty) {
      return setState(() => _error = 'Please provide at least one contact method: Phone, WhatsApp, or Email.');
    }
    if (_days.isEmpty) return setState(() => _error = 'Select at least one opening day.');
    if (_city == null) return setState(() => _error = 'Please choose the city.');
    setState(() {
      _saving = true;
      _error = null;
    });
    String? orNull(String k) => _v(k).isEmpty ? null : _v(k);
    final hours = {
      'mode': 'SAME',
      'days': {
        for (final d in Business.weekdays)
          if (_days.contains(d)) d: _allDay ? {'open': '00:00', 'close': '23:59', 'is24h': true} : {'open': _open, 'close': _close},
      },
    };
    final editing = widget.existing != null;
    final fields = <String, Object?>{
      'name': _v('name'),
      'categoryId': _category!.id,
      'description': _v('description'),
      'address': _v('address'),
      'city': _city!.name,
      'cityId': _city!.intId,
      'state': _state?.name,
      'stateId': _state?.intId,
      'country': _country?.name,
      'countryId': _country?.intId,
      'pincode': orNull('pincode'),
      'phone': editing ? _v('phone') : orNull('phone'),
      'whatsapp': editing ? _v('whatsapp') : orNull('whatsapp'),
      'email': orNull('email'),
      'website': normaliseUrl(_v('website')),
      'mapsLink': normaliseUrl(_v('mapsLink')),
      'visibilityType': _visibility,
      'openingHoursJson': hours,
      'openingDays': [for (final d in Business.weekdays) if (_days.contains(d)) d].join(','),
      if (editing) ...{
        'existingImages': jsonEncode(_keptImages),
        'existingMenuImages': jsonEncode(_keptMenu),
      },
    };
    final error = await submitListing(
      context,
      ref,
      kind: ListingKind.business,
      fields: fields,
      id: widget.existing?.id,
      files: {
        if (_logo != null) 'logo': [_logo!],
        if (_newImages.isNotEmpty) 'images': _newImages,
        if (_newMenu.isNotEmpty) 'menuImages': _newMenu,
      },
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
    return FormScaffold(
      title: editing ? 'Edit business' : 'Add your business',
      children: [
        if (widget.existing?.status == 'NEEDS_INFO')
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InfoBanner(message: tr('Admin asked for changes: ${widget.existing!.rejectionReason ?? ''}'), icon: Icons.help_outline),
          ),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SingleImagePicker(
                label: tr('Logo'),
                existingPath: widget.existing?.logo,
                picked: _logo,
                onPicked: (p) => setState(() => _logo = p),
                icon: Icons.storefront_outlined,
              ),
              const SizedBox(height: 12),
              _field('name', 'Business name', required: true, max: 100, validator: (v) => requiredText(v, 'Business name', min: 2)),
              PickerField(label: tr('Category'), value: _category?.name, required: true, onTap: _pickCategory),
              const SizedBox(height: 12),
              _field('description', 'Description', lines: 4, max: 1000, required: true,
                  validator: (v) => requiredText(v, 'Description', min: 10)),
              const FormSectionTitle('Location'),
              LocationFields(
                country: _country,
                state: _state,
                city: _city,
                requireCity: true,
                onChanged: (c, s, ci) => setState(() {
                  _country = c;
                  _state = s;
                  _city = ci;
                }),
              ),
              const SizedBox(height: 12),
              _field('address', 'Street address', lines: 2, max: 500, required: true,
                  validator: (v) => requiredText(v, 'Address', min: 5)),
              _field('pincode', 'Postcode / PIN', max: 12),
              _field('mapsLink', 'Google Maps link', keyboard: TextInputType.url, validator: optionalUrl),
              ChoiceRow<String>(
                label: tr('Who can see this business?'),
                options: const [('COUNTRY', 'My country'), ('WORLDWIDE', 'Worldwide')],
                value: _visibility,
                onChanged: (v) => setState(() => _visibility = v),
              ),
              const FormSectionTitle('Contact (at least one)'),
              _field('phone', 'Phone', keyboard: TextInputType.phone),
              _field('whatsapp', 'WhatsApp', keyboard: TextInputType.phone),
              _field('email', 'Email', keyboard: TextInputType.emailAddress, validator: optionalEmail),
              _field('website', 'Website', keyboard: TextInputType.url, validator: optionalUrl),
              const FormSectionTitle('Opening hours'),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final d in Business.weekdays)
                  FilterChip(
                    label: Text(d.substring(0, 1) + d.substring(1).toLowerCase()),
                    selected: _days.contains(d),
                    onSelected: (on) => setState(() => on ? _days.add(d) : _days.remove(d)),
                  ),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('Open 24 hours')),
                value: _allDay,
                onChanged: (v) => setState(() => _allDay = v),
              ),
              if (!_allDay)
                Row(children: [
                  Expanded(child: TimeField(label: tr('Opens'), value: _open, required: true, onChanged: (v) => setState(() => _open = v ?? _open))),
                  const SizedBox(width: 12),
                  Expanded(child: TimeField(label: tr('Closes'), value: _close, required: true, onChanged: (v) => setState(() => _close = v ?? _close))),
                ]),
              const FormSectionTitle('Photos'),
              GalleryPicker(
                kept: _keptImages,
                added: _newImages,
                onChanged: (k, a) => setState(() {
                  _keptImages = k;
                  _newImages = a;
                }),
              ),
              const FormSectionTitle('Menu / price list'),
              GalleryPicker(
                kept: _keptMenu,
                added: _newMenu,
                onChanged: (k, a) => setState(() {
                  _keptMenu = k;
                  _newMenu = a;
                }),
              ),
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
