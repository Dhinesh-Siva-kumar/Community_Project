import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/reference/reference_data.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../data/catalogue_repository.dart';
import 'student_forms.dart';

class _Search extends Notifier<String> {
  @override
  String build() => '';

  void set(String v) => state = v.trim();
}

final _universitySearchProvider = NotifierProvider.autoDispose<_Search, String>(_Search.new);
final _courseSearchProvider = NotifierProvider.autoDispose<_Search, String>(_Search.new);

class UniversitiesController extends PagedController<CatalogueUniversity> {
  late String _q;

  @override
  Future<Paged<CatalogueUniversity>> build() {
    _q = ref.watch(_universitySearchProvider);
    return fetchPage(1);
  }

  @override
  Future<Paged<CatalogueUniversity>> fetchPage(int page) =>
      ref.read(catalogueRepositoryProvider).universities(page: page, search: _q);
}

final universitiesProvider =
    AsyncNotifierProvider.autoDispose<UniversitiesController, Paged<CatalogueUniversity>>(UniversitiesController.new);

class CoursesController extends PagedController<CatalogueCourse> {
  late String _q;

  @override
  Future<Paged<CatalogueCourse>> build() {
    _q = ref.watch(_courseSearchProvider);
    return fetchPage(1);
  }

  @override
  Future<Paged<CatalogueCourse>> fetchPage(int page) => ref.read(catalogueRepositoryProvider).courses(page: page, search: _q);
}

final coursesProvider = AsyncNotifierProvider.autoDispose<CoursesController, Paged<CatalogueCourse>>(CoursesController.new);

final universityCoursesProvider = FutureProvider.autoDispose.family<List<UniversityCourseLink>, int>(
  (ref, id) => ref.watch(catalogueRepositoryProvider).universityCourses(id),
);

/// Runs a catalogue write, showing a snack on success or the server message.
Future<bool> _run(BuildContext context, Future<void> Function() action, String done) async {
  try {
    await action();
    if (context.mounted) context.showSnack(tr(done));
    return true;
  } on ApiException catch (e) {
    if (context.mounted) context.showSnack(e.message, error: true);
    return false;
  }
}

class _SearchField extends ConsumerStatefulWidget {
  const _SearchField({required this.provider, required this.hint});

  final NotifierProvider<_Search, String> provider;
  final String hint;

  @override
  ConsumerState<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends ConsumerState<_SearchField> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        onChanged: (v) {
          _debounce?.cancel();
          _debounce = Timer(const Duration(milliseconds: 350), () => ref.read(widget.provider.notifier).set(v));
        },
        decoration: InputDecoration(hintText: tr(widget.hint), prefixIcon: const Icon(Icons.search), isDense: true),
      );
}

/// Students ▸ Catalogue tab: Universities / Courses.
class CatalogueTab extends StatefulWidget {
  const CatalogueTab({super.key});

  @override
  State<CatalogueTab> createState() => _CatalogueTabState();
}

class _CatalogueTabState extends State<CatalogueTab> {
  bool _courses = false;

  @override
  Widget build(BuildContext context) {
    final toggle = SegmentedButton<bool>(
      segments: [
        ButtonSegment(value: false, label: Text(tr('Universities')), icon: const Icon(Icons.account_balance_outlined)),
        ButtonSegment(value: true, label: Text(tr('Courses')), icon: const Icon(Icons.menu_book_outlined)),
      ],
      selected: {_courses},
      onSelectionChanged: (v) => setState(() => _courses = v.first),
    );
    return _courses ? _Courses(toggle: toggle) : _Universities(toggle: toggle);
  }
}

class _Universities extends ConsumerWidget {
  const _Universities({required this.toggle});

  final Widget toggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    Future<void> edit([CatalogueUniversity? u]) async {
      final saved = await showDialog<bool>(context: context, builder: (_) => UniversityDialog(existing: u));
      if (saved == true) ref.invalidate(universitiesProvider);
    }

    return PagedListView<CatalogueUniversity>(
      provider: universitiesProvider,
      separator: 6,
      emptyIcon: Icons.account_balance_outlined,
      emptyMessage: tr('No universities yet.'),
      header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        toggle,
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _SearchField(provider: _universitySearchProvider, hint: 'Search universities')),
          const SizedBox(width: 8),
          IconButton.filled(tooltip: tr('Add university'), icon: const Icon(Icons.add), onPressed: edit),
        ]),
      ]),
      itemBuilder: (context, u) => Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          onTap: () => context.push(AppRoutes.adminUniversity(u.id), extra: u),
          title: Text(u.name),
          subtitle: Text(
            [if (u.place.isNotEmpty) u.place, tr('${u.courseCount} courses · ${u.studentCount} students')].join('\n'),
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          isThreeLine: u.place.isNotEmpty,
          trailing: PopupMenuButton<String>(
            tooltip: tr('Actions'),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(tr('Edit'))),
              PopupMenuItem(value: 'delete', child: Text(tr('Delete'))),
            ],
            onSelected: (a) async {
              if (a == 'edit') return edit(u);
              final ok = await confirmAction(
                context,
                title: tr('Delete ${u.name}?'),
                message: tr('Universities used by student profiles cannot be deleted.'),
                confirmLabel: tr('Delete'),
                destructive: true,
              );
              if (ok && context.mounted && await _run(context, () => ref.read(catalogueRepositoryProvider).deleteUniversity(u.id), 'University deleted')) {
                ref.invalidate(universitiesProvider);
              }
            },
          ),
        ),
      ),
    );
  }
}

class _Courses extends ConsumerWidget {
  const _Courses({required this.toggle});

  final Widget toggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> edit([CatalogueCourse? c]) async {
      final name = await showReasonDialog(
        context,
        title: tr(c == null ? 'Add course' : 'Edit course'),
        message: c?.name,
        confirmLabel: tr('Save'),
        mustProvide: true,
        maxLength: 200,
      );
      if (name == null || !context.mounted) return;
      if (await _run(context, () => ref.read(catalogueRepositoryProvider).saveCourse(id: c?.id, name: name), 'Course saved')) {
        ref.invalidate(coursesProvider);
      }
    }

    return PagedListView<CatalogueCourse>(
      provider: coursesProvider,
      separator: 6,
      emptyIcon: Icons.menu_book_outlined,
      emptyMessage: tr('No courses yet.'),
      header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        toggle,
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _SearchField(provider: _courseSearchProvider, hint: 'Search courses')),
          const SizedBox(width: 8),
          IconButton.filled(tooltip: tr('Add course'), icon: const Icon(Icons.add), onPressed: edit),
        ]),
      ]),
      itemBuilder: (context, c) => Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          title: Text(c.name),
          subtitle: Text(tr('${c.studentCount} students')),
          trailing: PopupMenuButton<String>(
            tooltip: tr('Actions'),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(tr('Rename'))),
              PopupMenuItem(value: 'delete', child: Text(tr('Delete'))),
            ],
            onSelected: (a) async {
              if (a == 'edit') return edit(c);
              final ok = await confirmAction(
                context,
                title: tr('Delete ${c.name}?'),
                message: tr('It is also removed from every university that offers it.'),
                confirmLabel: tr('Delete'),
                destructive: true,
              );
              if (ok && context.mounted && await _run(context, () => ref.read(catalogueRepositoryProvider).deleteCourse(c.id), 'Course deleted')) {
                ref.invalidate(coursesProvider);
              }
            },
          ),
        ),
      ),
    );
  }
}

/// Add / edit a university: name + location (country required).
class UniversityDialog extends ConsumerStatefulWidget {
  const UniversityDialog({super.key, this.existing});

  final CatalogueUniversity? existing;

  @override
  ConsumerState<UniversityDialog> createState() => _UniversityDialogState();
}

class _UniversityDialogState extends ConsumerState<UniversityDialog> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late RefItem? _country = _ref(widget.existing?.countryId, widget.existing?.countryName);
  late RefItem? _state = _ref(widget.existing?.regionId, widget.existing?.regionName);
  late RefItem? _city = _ref(widget.existing?.cityId, widget.existing?.cityName);
  bool _saving = false;
  String? _error;

  static RefItem? _ref(int? id, String? name) => id == null ? null : RefItem('$id', name ?? '');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final country = int.tryParse(_country?.id ?? '');
    if (_name.text.trim().isEmpty || country == null) {
      setState(() => _error = tr('Name and country are required'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(catalogueRepositoryProvider).saveUniversity(
            id: widget.existing?.id,
            name: _name.text,
            countryId: country,
            regionId: int.tryParse(_state?.id ?? ''),
            cityId: int.tryParse(_city?.id ?? ''),
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr(widget.existing == null ? 'Add university' : 'Edit university')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: _name, decoration: InputDecoration(labelText: tr('Name'))),
            const SizedBox(height: 12),
            LocationFields(
              country: _country,
              state: _state,
              city: _city,
              onChanged: (c, s, ci) => setState(() {
                _country = c;
                _state = s;
                _city = ci;
              }),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('Save'))),
        ],
      );
}

/// A university's courses by study level, with add / remove.
class UniversityCoursesScreen extends ConsumerWidget {
  const UniversityCoursesScreen({super.key, required this.universityId, this.university});

  final int universityId;
  final CatalogueUniversity? university;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final picked = await showDialog<(CatalogueCourse, String?)>(context: context, builder: (_) => const _LinkCourseDialog());
    if (picked == null || !context.mounted) return;
    final ok = await _run(
      context,
      () => ref.read(catalogueRepositoryProvider).linkCourse(universityId, picked.$1.id, picked.$2),
      'Course added',
    );
    if (ok) ref.invalidate(universityCoursesProvider(universityId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final links = ref.watch(universityCoursesProvider(universityId));
    return Scaffold(
      appBar: AppBar(title: Text(university?.name ?? tr('University courses'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: Text(tr('Add course')),
      ),
      body: SafeArea(
        child: AsyncSection<List<UniversityCourseLink>>(
          value: links,
          onRetry: () => ref.invalidate(universityCoursesProvider(universityId)),
          data: (list) => list.isEmpty
              ? EmptyHint(message: tr('No courses linked yet.'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  children: [
                    if (university != null && university!.place.isNotEmpty)
                      Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(university!.place)),
                    for (final l in list)
                      Card(
                        child: ListTile(
                          title: Text(l.courseName),
                          subtitle: Text(tr(l.studyLevel ?? 'Any level')),
                          trailing: IconButton(
                            tooltip: tr('Remove'),
                            icon: const Icon(Icons.link_off),
                            onPressed: () async {
                              final ok = await confirmAction(
                                context,
                                title: tr('Remove ${l.courseName}?'),
                                message: tr('Students can no longer pick this course for this university.'),
                                confirmLabel: tr('Remove'),
                                destructive: true,
                              );
                              if (ok && context.mounted && await _run(context, () => ref.read(catalogueRepositoryProvider).unlinkCourse(l.id), 'Course removed')) {
                                ref.invalidate(universityCoursesProvider(universityId));
                              }
                            },
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _LinkCourseDialog extends ConsumerStatefulWidget {
  const _LinkCourseDialog();

  @override
  ConsumerState<_LinkCourseDialog> createState() => _LinkCourseDialogState();
}

class _LinkCourseDialogState extends ConsumerState<_LinkCourseDialog> {
  Timer? _debounce;
  String _q = '';
  CatalogueCourse? _course;
  String? _level;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(_courseLookupProvider(_q));
    return AlertDialog(
      title: Text(tr('Add course')),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            decoration: InputDecoration(hintText: tr('Search courses'), prefixIcon: const Icon(Icons.search), isDense: true),
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 300), () => setState(() => _q = v.trim()));
            },
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 200,
            child: results.when(
              data: (list) => list.isEmpty
                  ? Center(child: Text(tr('No courses found. Add it in the Courses list first.'), textAlign: TextAlign.center))
                  : ListView(children: [
                      for (final c in list)
                        ListTile(
                          dense: true,
                          selected: _course?.id == c.id,
                          leading: Icon(_course?.id == c.id ? Icons.radio_button_checked : Icons.radio_button_off),
                          title: Text(c.name),
                          onTap: () => setState(() => _course = c),
                        ),
                    ]),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(e is ApiException ? e.message : '$e')),
            ),
          ),
          const SizedBox(height: 8),
          Text(tr('Study level'), style: Theme.of(context).textTheme.labelLarge),
          Wrap(spacing: 6, children: [
            ChoiceChip(label: Text(tr('Any level')), selected: _level == null, onSelected: (_) => setState(() => _level = null)),
            for (final l in StudentProfileFormScreen.studyLevels)
              ChoiceChip(label: Text(tr(l)), selected: _level == l, onSelected: (_) => setState(() => _level = l)),
          ]),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Cancel'))),
        FilledButton(
          onPressed: _course == null ? null : () => Navigator.of(context).pop((_course!, _level)),
          child: Text(tr('Add')),
        ),
      ],
    );
  }
}

final _courseLookupProvider = FutureProvider.autoDispose.family<List<CatalogueCourse>, String>(
  (ref, q) async => (await ref.watch(catalogueRepositoryProvider).courses(search: q, limit: 50)).items,
);
