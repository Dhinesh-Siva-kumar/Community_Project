import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/reference/reference_data.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../../../core/widgets/form_fields.dart';
import '../../../../core/widgets/form_scaffold.dart';
import '../../../../core/widgets/loading_button.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../community/domain/entities/community.dart';
import '../../domain/listing.dart';
import 'form_helpers.dart';

/// Post (or edit [existing]) a job — the web job form's fields and rules.
class JobFormScreen extends ConsumerStatefulWidget {
  const JobFormScreen({super.key, this.existing});

  final Job? existing;

  @override
  ConsumerState<JobFormScreen> createState() => _JobFormScreenState();
}

class _JobFormScreenState extends ConsumerState<JobFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _t = <String, TextEditingController>{};
  late String _jobType = widget.existing?.jobType ?? 'Full-time';
  late String _workMode = widget.existing?.workMode ?? 'On-site';
  late String _shift = widget.existing?.shiftType ?? 'Day';
  late String _salaryType = 'Monthly';
  late bool _salaryHidden = widget.existing?.salaryHidden ?? false;
  late String _visibility = widget.existing?.visibilityType ?? 'COUNTRY';
  late String _visa = widget.existing?.visaSponsorship ?? 'Not Specified';
  late DateTime? _deadline = widget.existing?.applicationDeadline;
  RefItem? _country, _state, _city;
  PickedImage? _logo;
  bool _saving = false;
  String? _error;

  static const _textFields = [
    'title', 'description', 'companyName', 'companyWebsite', 'fullAddress', 'openings', 'expMin', 'expMax', //
    'education', 'salaryMin', 'salaryMax', 'salaryCurrency', 'skills', 'responsibilities', 'requirements',
    'qualifications', 'benefits', 'applicationUrl', 'contactPerson', 'contactEmail', 'contactPhone',
  ];

  @override
  void initState() {
    super.initState();
    final j = widget.existing;
    final initial = <String, String?>{
      'title': j?.title,
      'description': j?.description,
      'companyName': j?.companyName,
      'companyWebsite': j?.companyWebsite,
      'fullAddress': j?.fullAddress,
      'openings': '${j?.openings ?? 1}',
      'expMin': j?.expMin?.toString(),
      'expMax': j?.expMax?.toString(),
      'education': j?.education,
      'salaryMin': j?.salaryMin?.toString(),
      'salaryMax': j?.salaryMax?.toString(),
      'salaryCurrency': j?.salaryCurrency ?? 'INR',
      'skills': j?.skills.join(', '),
      'responsibilities': j?.responsibilities,
      'requirements': j?.requirements,
      'qualifications': j?.qualifications,
      'benefits': j?.benefits,
      'applicationUrl': j?.applicationUrl,
      'contactPerson': j?.contactPerson,
      'contactEmail': j?.contactEmail,
      'contactPhone': j?.contactPhone,
    };
    for (final f in _textFields) {
      _t[f] = TextEditingController(text: initial[f] ?? '');
    }
    if (j?.salaryType != null) _salaryType = j!.salaryType!;
    final user = ref.read(currentUserProvider);
    final cId = j?.countryId ?? user?.countryId;
    if (cId != null) _country = RefItem('$cId', j?.country ?? user?.country ?? '');
    if (j?.stateId != null) _state = RefItem('${j!.stateId}', j.state ?? '');
    if (j?.cityId != null) _city = RefItem('${j!.cityId}', j.city ?? '');
  }

  @override
  void dispose() {
    for (final c in _t.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _v(String k) => _t[k]!.text.trim();
  int? _n(String k) => int.tryParse(_v(k));

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    final sMin = _n('salaryMin'), sMax = _n('salaryMax'), eMin = _n('expMin'), eMax = _n('expMax');
    if (sMin != null && sMax != null && sMin > sMax) return setState(() => _error = 'Minimum salary is more than maximum.');
    if (eMin != null && eMax != null && eMin > eMax) return setState(() => _error = 'Minimum experience is more than maximum.');
    setState(() {
      _saving = true;
      _error = null;
    });
    final remote = _workMode == 'Remote';
    final skills = [for (final s in _v('skills').split(',')) if (s.trim().isNotEmpty) s.trim()];
    String? orNull(String k) => _v(k).isEmpty ? null : _v(k);
    final fields = <String, Object?>{
      'title': _v('title'),
      'description': _v('description'),
      'companyName': orNull('companyName'),
      'companyWebsite': normaliseUrl(_v('companyWebsite')),
      'jobType': _jobType,
      'workMode': _workMode,
      'shiftType': _shift,
      'visibilityType': _visibility,
      'visaSponsorship': _visa,
      'countryId': _country?.intId,
      'country': _country?.name,
      if (!remote) ...{
        'stateId': _state?.intId,
        'state': _state?.name,
        'cityId': _city?.intId,
        'city': _city?.name,
        'fullAddress': orNull('fullAddress'),
      },
      'openings': _n('openings') ?? 1,
      'expMin': eMin,
      'expMax': eMax,
      'education': orNull('education'),
      'salaryMin': sMin,
      'salaryMax': sMax,
      'salaryCurrency': orNull('salaryCurrency'),
      'salaryType': _salaryType,
      'salaryHidden': _salaryHidden,
      if (skills.isNotEmpty) 'skills': skills,
      'responsibilities': orNull('responsibilities'),
      'requirements': orNull('requirements'),
      'qualifications': orNull('qualifications'),
      'benefits': orNull('benefits'),
      'applicationUrl': normaliseUrl(_v('applicationUrl')),
      'contactPerson': orNull('contactPerson'),
      'contactEmail': orNull('contactEmail'),
      'contactPhone': orNull('contactPhone'),
      'applicationDeadline': _deadline == null ? null : DateFormat('yyyy-MM-dd').format(_deadline!),
    };
    final error = await submitListing(
      context,
      ref,
      kind: ListingKind.jobs,
      fields: fields,
      id: widget.existing?.id,
      files: {if (_logo != null) 'logo': [_logo!]},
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
      title: editing ? 'Edit job' : 'Post a job',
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
              _field('title', 'Job title', required: true, max: 150, validator: (v) => requiredText(v, 'Job title', min: 3)),
              _field('description', 'Job description', lines: 4, required: true),
              const FormSectionTitle('Company'),
              SingleImagePicker(
                label: tr('Company logo'),
                existingPath: widget.existing?.companyLogo,
                picked: _logo,
                onPicked: (p) => setState(() => _logo = p),
                icon: Icons.business_outlined,
              ),
              const SizedBox(height: 12),
              _field('companyName', 'Company name', max: 150),
              _field('companyWebsite', 'Company website', keyboard: TextInputType.url, validator: optionalUrl),
              const FormSectionTitle('Role'),
              ChoiceRow<String>(
                label: tr('Job type'),
                options: [for (final t in const ['Full-time', 'Part-time', 'Contract', 'Freelance', 'Internship', 'Temporary']) (t, t)],
                value: _jobType,
                onChanged: (v) => setState(() => _jobType = v),
              ),
              const SizedBox(height: 12),
              ChoiceRow<String>(
                label: tr('Work mode'),
                options: const [('On-site', 'On-site'), ('Hybrid', 'Hybrid'), ('Remote', 'Remote')],
                value: _workMode,
                onChanged: (v) => setState(() => _workMode = v),
              ),
              const SizedBox(height: 12),
              ChoiceRow<String>(
                label: tr('Shift'),
                options: const [('Day', 'Day'), ('Night', 'Night'), ('Rotational', 'Rotational'), ('Flexible', 'Flexible')],
                value: _shift,
                onChanged: (v) => setState(() => _shift = v),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: _field('openings', 'Openings', keyboard: TextInputType.number, required: true,
                    validator: (v) => (int.tryParse(v ?? '') ?? 0) < 1 ? 'At least 1' : null)),
                const SizedBox(width: 12),
                Expanded(child: _field('education', 'Education')),
              ]),
              Row(children: [
                Expanded(child: _field('expMin', 'Min experience (yrs)', keyboard: TextInputType.number)),
                const SizedBox(width: 12),
                Expanded(child: _field('expMax', 'Max experience (yrs)', keyboard: TextInputType.number)),
              ]),
              _field('skills', 'Skills (comma separated)'),
              const FormSectionTitle('Location'),
              LocationFields(
                country: _country,
                state: _state,
                city: _city,
                showDivisions: _workMode != 'Remote',
                requireCountry: _visibility == 'COUNTRY',
                onChanged: (c, s, ci) => setState(() {
                  _country = c;
                  _state = s;
                  _city = ci;
                }),
              ),
              const SizedBox(height: 12),
              if (_workMode != 'Remote') _field('fullAddress', 'Full address', lines: 2),
              ChoiceRow<String>(
                label: tr('Who can see this job?'),
                options: const [('COUNTRY', 'My country'), ('WORLDWIDE', 'Worldwide')],
                value: _visibility,
                onChanged: (v) => setState(() => _visibility = v),
              ),
              const FormSectionTitle('Salary'),
              Row(children: [
                Expanded(child: _field('salaryMin', 'Min', keyboard: TextInputType.number)),
                const SizedBox(width: 12),
                Expanded(child: _field('salaryMax', 'Max', keyboard: TextInputType.number)),
                const SizedBox(width: 12),
                SizedBox(width: 90, child: _field('salaryCurrency', 'Currency', max: 5)),
              ]),
              ChoiceRow<String>(
                options: [for (final t in const ['Monthly', 'Annual', 'Hourly', 'Fixed', 'Negotiable']) (t, t)],
                value: _salaryType,
                onChanged: (v) => setState(() => _salaryType = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('Hide salary from applicants')),
                value: _salaryHidden,
                onChanged: (v) => setState(() => _salaryHidden = v),
              ),
              const FormSectionTitle('Details'),
              _field('responsibilities', 'Responsibilities', lines: 3),
              _field('requirements', 'Requirements', lines: 3),
              _field('qualifications', 'Qualifications', lines: 2),
              _field('benefits', 'Benefits', lines: 2),
              ChoiceRow<String>(
                label: tr('Visa sponsorship'),
                options: const [('Available', 'Available'), ('Not Available', 'Not available'), ('Not Specified', 'Not specified')],
                value: _visa,
                onChanged: (v) => setState(() => _visa = v),
              ),
              const FormSectionTitle('How to apply'),
              _field('applicationUrl', 'Application link', keyboard: TextInputType.url, validator: optionalUrl),
              _field('contactPerson', 'Contact person'),
              _field('contactEmail', 'Contact email', keyboard: TextInputType.emailAddress, validator: optionalEmail),
              _field('contactPhone', 'Contact phone', keyboard: TextInputType.phone),
              DateField(
                label: tr('Apply by'),
                value: _deadline,
                firstDate: DateTime.now(),
                onChanged: (d) => setState(() => _deadline = d),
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
