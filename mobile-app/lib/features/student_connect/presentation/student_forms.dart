import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/reference/reference_data.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/form_scaffold.dart';
import '../../../core/widgets/loading_button.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../community/domain/entities/community.dart';
import '../../community/presentation/screens/create_post_screen.dart';
import '../../listings/presentation/forms/form_helpers.dart';
import '../data/student_connect_repository.dart';
import 'student_connect_controllers.dart';

final studentConfigProvider = FutureProvider.autoDispose<StudentConnectConfig>(
  (ref) => ref.watch(studentConnectRepositoryProvider).config(),
);

/// Register (or, when [existing] is set, edit) the user's Student Connect
/// profile — the web registration wizard as one form.
class StudentProfileFormScreen extends ConsumerStatefulWidget {
  const StudentProfileFormScreen({super.key, this.existing});

  final StudentProfile? existing;

  static const studyLevels = ["Bachelor's", "Master's", 'PhD', 'Diploma'];

  @override
  ConsumerState<StudentProfileFormScreen> createState() => _StudentProfileFormScreenState();
}

class _StudentProfileFormScreenState extends ConsumerState<StudentProfileFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _t = <String, TextEditingController>{};
  RefItem? _country, _region, _city, _university, _previousCountry;
  late String _graduateStatus;
  String? _studyLevel;
  PickedImage? _photo;
  ({String name, Uint8List bytes, String mime})? _document;
  String? _documentName;
  bool _saving = false;
  String? _error;

  Map<String, dynamic> get _raw => widget.existing?.raw ?? const {};
  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final r = _raw;
    String? s(String k) => r[k] is String ? r[k] as String : null;
    RefItem? item(String idKey, String? name) => r[idKey] is num ? RefItem('${r[idKey]}', name ?? '') : null;
    final user = ref.read(currentUserProvider);
    for (final (k, v) in [
      ('firstName', s('firstName') ?? user?.displayName.split(' ').first),
      ('course', s('course')),
      ('yearOfStudy', s('yearOfStudy')),
      ('languages', (r['languages'] as List<dynamic>?)?.join(', ') ?? 'Tamil, English'),
      ('shortIntro', s('shortIntro')),
      ('academicBackground', s('academicBackground')),
      ('universityFreeText', s('universityFreeText')),
      ('cityFreeText', s('cityFreeText')),
    ]) {
      _t[k] = TextEditingController(text: v ?? '');
    }
    _graduateStatus = s('graduateStatus') ?? 'current_student';
    _studyLevel = s('studyLevel');
    _country = item('countryId', s('countryName'));
    _region = item('regionId', s('regionName'));
    _city = item('cityId', s('cityName'));
    _university = item('universityId', s('universityName'));
    _previousCountry = item('previousCountryId', s('previousCountryName'));
    final doc = r['verificationDocument'];
    if (doc is Map<String, dynamic>) _documentName = doc['name'] as String?;
  }

  @override
  void dispose() {
    for (final c in _t.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _v(String k) => _t[k]!.text.trim();

  Future<void> _pickPhoto() async {
    final f = await ref.read(imagePickerProvider).pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    if (f == null) return;
    final img = PickedImage(name: f.name, bytes: await f.readAsBytes());
    if (mounted) setState(() => _photo = img);
  }

  static const _documentMimes = {
    'pdf': 'application/pdf',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
  };
  static const _documentMaxBytes = 10 * 1024 * 1024;

  /// Student ID / enrolment letter: a PDF or a photo, up to 10 MB (the server's limit).
  Future<void> _pickDocument() async {
    final PlatformFile? f;
    try {
      f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: _documentMimes.keys.toList());
    } catch (_) {
      if (mounted) setState(() => _error = tr("Couldn't open the file picker."));
      return;
    }
    if (f == null || !mounted) return;
    final ext = f.name.contains('.') ? f.name.split('.').last.toLowerCase() : '';
    final mime = _documentMimes[ext];
    if (mime == null) {
      setState(() => _error = tr('Upload a PDF, JPG, PNG or WebP file.'));
      return;
    }
    final Uint8List bytes;
    try {
      bytes = await f.readAsBytes();
    } catch (_) {
      if (mounted) setState(() => _error = tr("Couldn't read that file."));
      return;
    }
    if (!mounted) return;
    if (bytes.length > _documentMaxBytes) {
      setState(() => _error = tr('That file is too large (10 MB max).'));
      return;
    }
    final name = f.name;
    setState(() {
      _error = null;
      _document = (name: name, bytes: bytes, mime: mime);
    });
  }

  Future<void> _pickRef(String title, Future<List<RefItem>> Function() load, void Function(RefItem) apply) async {
    try {
      final items = await load();
      if (!mounted) return;
      if (items.isEmpty) {
        setState(() => _error = 'No $title options yet — type it in instead.');
        return;
      }
      final picked = await showSearchPicker<RefItem>(context, title: title, items: items, label: (i) => i.name);
      if (picked != null) setState(() => apply(picked));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    final languages = [for (final l in _v('languages').split(',')) if (l.trim().isNotEmpty) l.trim()];
    if (languages.isEmpty) return setState(() => _error = 'Add at least one language.');
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(studentConnectRepositoryProvider);
    try {
      String? photoUrl;
      if (_photo != null) {
        photoUrl = await ref.read(referenceRepositoryProvider).uploadImage(
              folder: 'student-connect',
              filename: _photo!.name,
              bytes: _photo!.bytes,
              subtype: _photo!.subtype,
            );
      }
      String? document;
      if (_document != null) {
        document = await repo.uploadDocument(_document!.name, _document!.bytes, _document!.mime);
      }
      String? opt(String k) => _v(k).isEmpty ? null : _v(k);
      final body = <String, Object?>{
        'firstName': _v('firstName'),
        'photoUrl': ?photoUrl,
        'countryId': _country!.intId,
        'regionId': _region?.intId,
        'cityId': _city?.intId,
        'cityFreeText': _city == null ? opt('cityFreeText') : null,
        'universityId': _university?.intId,
        'universityFreeText': _university == null ? opt('universityFreeText') : null,
        'course': _v('course'),
        'graduateStatus': _graduateStatus,
        'studyLevel': _studyLevel,
        'yearOfStudy': _v('yearOfStudy'),
        'languages': languages,
        'shortIntro': _v('shortIntro'),
        'previousCountryId': _previousCountry?.intId,
        'academicBackground': opt('academicBackground'),
        'verificationDocument': ?document,
      }..removeWhere((k, v) => v == null && !_editing);
      _editing ? await repo.updateMe(body) : await repo.register(body);
      ref.invalidate(myStudentProfileProvider);
      if (mounted) context.pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.fieldErrors.values.firstOrNull ?? e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String key, String label, {int lines = 1, int? max, bool required = false, String? helper}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _t[key],
          minLines: lines,
          maxLines: lines == 1 ? 1 : lines + 3,
          maxLength: max,
          decoration: InputDecoration(labelText: required ? '${tr(label)} *' : tr(label), helperText: helper, counterText: ''),
          validator: required ? (v) => requiredText(v, label) : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final prospective = _graduateStatus == 'prospective';
    return FormScaffold(
      title: _editing ? 'Edit student profile' : 'Join Student Connect',
      children: [
        if (widget.existing?.lastRejectionReason != null) ...[
          InfoBanner(message: tr('Admin asked for more info: ${widget.existing!.lastRejectionReason}'), icon: Icons.help_outline),
          const SizedBox(height: 12),
        ],
        Center(
          child: InkWell(
            onTap: _pickPhoto,
            customBorder: const CircleBorder(),
            child: _photo != null
                ? ClipOval(child: Image.memory(_photo!.bytes, width: 88, height: 88, fit: BoxFit.cover))
                : AppAvatar(name: _v('firstName'), imagePath: _raw['photoUrl'] as String?, size: 88),
          ),
        ),
        Center(child: TextButton(onPressed: _pickPhoto, child: Text(tr('Profile photo')))),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field('firstName', 'First name', max: 100, required: true),
              ChoiceRow<String>(
                label: tr('I am'),
                options: const [
                  ('prospective', 'Planning to study abroad'),
                  ('current_student', 'A current student'),
                  ('graduate', 'A graduate'),
                ],
                value: _graduateStatus,
                onChanged: (v) => setState(() => _graduateStatus = v),
              ),
              const FormSectionTitle('Where you study (or plan to)'),
              LocationFields(
                country: _country,
                state: _region,
                city: _city,
                onChanged: (c, s, ci) => setState(() {
                  if (c != _country) _university = null;
                  _country = c;
                  _region = s;
                  _city = ci;
                }),
              ),
              const SizedBox(height: 12),
              if (_city == null) _field('cityFreeText', 'City (if not listed)', max: 150),
              PickerField(
                label: tr('University'),
                value: _university?.name,
                onTap: _country?.intId == null
                    ? null
                    : () => _pickRef('University', () => ref.read(referenceRepositoryProvider).universities(_country!.intId!),
                        (u) => _university = u),
              ),
              const SizedBox(height: 12),
              if (_university == null) _field('universityFreeText', 'University (if not listed)', max: 200),
              _field('course', 'Course', max: 150, required: true),
              FormField<String>(
                validator: (_) => _studyLevel == null ? 'Study level is required' : null,
                builder: (state) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ChoiceRow<String>(
                      label: tr('Study level *'),
                      options: [for (final l in StudentProfileFormScreen.studyLevels) (l, l)],
                      value: _studyLevel,
                      onChanged: (v) => setState(() => _studyLevel = v),
                    ),
                    if (state.hasError)
                      Text(state.errorText!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _field('yearOfStudy', 'Year of study', max: 30, required: true, helper: 'e.g. 1st year, Final year, 2025 intake'),
              _field('languages', 'Languages (comma separated)', required: true),
              _field('shortIntro', 'Short intro', lines: 3, max: 500, required: true),
              const FormSectionTitle('Background (optional)'),
              PickerField(
                label: tr('Country you moved from'),
                value: _previousCountry?.name,
                onTap: () => _pickRef(
                  'Country',
                  () async => [for (final c in await ref.read(countriesProvider.future)) RefItem('${c.id}', c.name)],
                  (c) => _previousCountry = c,
                ),
              ),
              const SizedBox(height: 12),
              _field('academicBackground', 'Academic background', lines: 2, max: 1000),
              if (!prospective) ...[
                const FormSectionTitle('Verification'),
                Text(
                  tr('Upload your student ID or enrolment letter (PDF or photo) so an admin can verify you.'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _pickDocument,
                  icon: const Icon(Icons.badge_outlined),
                  label: Text(_document?.name ?? _documentName ?? tr('Choose document')),
                ),
              ],
            ],
          ),
        ),
        if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(message: _error!)],
        const SizedBox(height: 20),
        LoadingButton(label: _editing ? 'Save changes' : 'Create my profile', loading: _saving, onPressed: _submit),
      ],
    );
  }
}

/// Apply to mentor (or edit mentor settings when already a mentor).
class MentorFormScreen extends ConsumerStatefulWidget {
  const MentorFormScreen({super.key, required this.profile});

  final StudentProfile profile;

  @override
  ConsumerState<MentorFormScreen> createState() => _MentorFormScreenState();
}

class _MentorFormScreenState extends ConsumerState<MentorFormScreen> {
  late final _bio = TextEditingController(text: widget.profile.mentorBio ?? widget.profile.raw['mentorBio'] as String?);
  late final Set<String> _areas = {...widget.profile.guidanceAreas};
  late String _availability = widget.profile.availability ?? 'available';
  late String _type = widget.profile.mentoringType ?? 'free_chat';
  late bool _active = widget.profile.mentorStatus != 'inactive';
  bool _saving = false;
  String? _error;

  bool get _isMentor => widget.profile.mentorStatus == 'verified' || widget.profile.mentorStatus == 'inactive';

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_areas.isEmpty) return setState(() => _error = 'Pick at least one area you can help with.');
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(studentConnectRepositoryProvider);
    final bio = _bio.text.trim();
    final body = <String, Object?>{
      'guidanceAreas': _areas.toList(),
      'mentoringType': _type,
      'availabilityStatus': _availability,
      // Settings accept null to clear; the application only takes a string.
      if (_isMentor) 'mentorBio': bio.isEmpty ? null : bio else if (bio.isNotEmpty) 'mentorBio': bio,
      if (_isMentor) 'active': _active,
    };
    try {
      _isMentor ? await repo.updateMentor(body) : await repo.applyMentor(body);
      ref.invalidate(myStudentProfileProvider);
      if (mounted) context.pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(studentConfigProvider);
    return FormScaffold(
      title: _isMentor ? 'Mentor settings' : 'Become a mentor',
      children: [
        if (!_isMentor)
          InfoBanner(message: tr('Verified students can mentor others. An admin reviews your application.')),
        const FormSectionTitle('I can help with'),
        AsyncSection<StudentConnectConfig>(
          value: config,
          onRetry: () => ref.invalidate(studentConfigProvider),
          data: (c) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final MapEntry(key: group, value: areas) in c.guidanceGroups.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(StudentProfile.areaLabel(group), style: Theme.of(context).textTheme.labelLarge),
                ),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final a in areas)
                    FilterChip(
                      label: Text(StudentProfile.areaLabel(a)),
                      selected: _areas.contains(a),
                      onSelected: (on) => setState(() => on ? _areas.add(a) : _areas.remove(a)),
                    ),
                ]),
              ],
              if (c.paidMentoring) ...[
                const FormSectionTitle('Mentoring type'),
                ChoiceRow<String>(
                  options: const [('free_chat', 'Free chat'), ('paid_chat', 'Paid chat'), ('paid_call', 'Paid call')],
                  value: _type,
                  onChanged: (v) => setState(() => _type = v),
                ),
              ],
            ],
          ),
        ),
        const FormSectionTitle('Availability'),
        ChoiceRow<String>(
          options: const [('available', 'Available'), ('busy', 'Busy'), ('unavailable', 'Unavailable')],
          value: _availability,
          onChanged: (v) => setState(() => _availability = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _bio,
          minLines: 3,
          maxLines: 6,
          maxLength: 1000,
          decoration: InputDecoration(labelText: tr('Mentor bio'), alignLabelWithHint: true),
        ),
        if (_isMentor)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Accepting mentees')),
            subtitle: Text(tr('Turn off to pause mentoring')),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
        if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(message: _error!)],
        const SizedBox(height: 20),
        LoadingButton(label: _isMentor ? 'Save' : 'Apply', loading: _saving, onPressed: _submit),
      ],
    );
  }
}
