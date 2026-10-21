import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/reference/reference_data.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../core/widgets/two_column_grid.dart';
import '../../admin_tools/presentation/admin_tools_controllers.dart';
import '../../listings/presentation/widgets/listing_cards.dart';
import '../data/admin_students_repository.dart';
import 'admin_student_detail.dart';
import 'catalogue_screens.dart';
import 'student_forms.dart';

final studentStatsProvider = FutureProvider.autoDispose<StudentStats>(
  (ref) => ref.watch(adminStudentsRepositoryProvider).stats(),
);

class _StatusFilter extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? v) => state = v;
}

final _studentStatusProvider = NotifierProvider.autoDispose<_StatusFilter, String?>(_StatusFilter.new);
final _studentSearchProvider = NotifierProvider.autoDispose<_StatusFilter, String?>(_StatusFilter.new);

/// Directory filters: `countryId`, `studyLevel`, `mentorStatus`, `active`, `sortBy`.
final studentAdminFiltersProvider =
    NotifierProvider<MapFilterController, Map<String, String>>(MapFilterController.new);
final _reportStatusProvider = NotifierProvider.autoDispose<_StatusFilter, String?>(_StatusFilter.new);

class AdminStudentsController extends PagedController<AdminStudent> {
  late String? _status, _search;
  late Map<String, String> _filters;

  @override
  Future<Paged<AdminStudent>> build() {
    _status = ref.watch(_studentStatusProvider);
    _search = ref.watch(_studentSearchProvider);
    _filters = ref.watch(studentAdminFiltersProvider);
    return fetchPage(1);
  }

  @override
  Future<Paged<AdminStudent>> fetchPage(int page) => ref
      .read(adminStudentsRepositoryProvider)
      .profiles(page: page, status: _status, search: _search, filters: _filters);
}

final adminStudentsProvider =
    AsyncNotifierProvider.autoDispose<AdminStudentsController, Paged<AdminStudent>>(AdminStudentsController.new);

class StudentReportsController extends PagedController<StudentReport> {
  late String? _status;

  @override
  Future<Paged<StudentReport>> build() {
    _status = ref.watch(_reportStatusProvider);
    return fetchPage(1);
  }

  @override
  Future<Paged<StudentReport>> fetchPage(int page) =>
      ref.read(adminStudentsRepositoryProvider).reports(page: page, status: _status);
}

final studentReportsProvider =
    AsyncNotifierProvider.autoDispose<StudentReportsController, Paged<StudentReport>>(StudentReportsController.new);

/// Admin ▸ More ▸ Students: overview stats, the student directory (with the
/// detail page), reports with the reported conversation, and the universities
/// & courses catalogue. Verification queues live in Approval.
class AdminStudentsScreen extends ConsumerWidget {
  const AdminStudentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(studentStatsProvider).value;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('Students')),
          actions: [
            TextButton(
              onPressed: () => context.go(AppRoutes.adminApprovalTab('students')),
              child: Text(tr('Verification queue')),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: tr('Overview')),
              Tab(text: tr('Students')),
              Tab(text: stats == null || stats.openReports == 0 ? tr('Reports') : '${tr('Reports')} (${stats.openReports})'),
              Tab(text: tr('Catalogue')),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(children: [
            const _Overview(),
            _Students(stats: stats),
            const _Reports(),
            const CatalogueTab(),
          ]),
        ),
      ),
    );
  }
}

class _Overview extends ConsumerWidget {
  const _Overview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(studentStatsProvider.future),
      child: AsyncSection<StudentStats>(
        value: ref.watch(studentStatsProvider),
        onRetry: () => ref.invalidate(studentStatsProvider),
        data: (st) {
          Widget counts(String title, List<NameCount> rows) {
            final max = rows.fold<int>(1, (m, r) => r.count > m ? r.count : m);
            return SectionCard(
              title: tr(title),
              child: rows.isEmpty
                  ? EmptyHint(message: tr('No data yet.'))
                  : Column(children: [
                      for (final r in rows)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(children: [
                            SizedBox(width: 120, child: Text(tr(r.name), overflow: TextOverflow.ellipsis)),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: r.count / max,
                                  minHeight: 10,
                                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(width: 36, child: Text('${r.count}', textAlign: TextAlign.end)),
                          ]),
                        ),
                    ]),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TwoColumnGrid(children: [
                StatTile(label: tr('Students'), value: '${st.total}', icon: Icons.school_outlined, color: AppColors.primaryDarker),
                StatTile(label: tr('Verified'), value: '${st.verified}', icon: Icons.verified_outlined, color: AppColors.success),
                StatTile(
                  label: tr('Awaiting review'),
                  value: '${st.pending}',
                  caption: tr('${st.needsInfo} need more info'),
                  icon: Icons.hourglass_top,
                  color: _amber,
                  onTap: () => context.go(AppRoutes.adminApprovalTab('students')),
                ),
                StatTile(
                  label: tr('Mentors'),
                  value: '${st.mentors}',
                  caption: tr('${st.pendingMentors} applications'),
                  icon: Icons.workspace_premium_outlined,
                  color: _indigo,
                ),
                StatTile(label: tr('Connections'), value: '${st.connections}', caption: tr('${st.pendingRequests} pending requests'), icon: Icons.people_alt_outlined, color: _teal),
                StatTile(label: tr('Open reports'), value: '${st.openReports}', icon: Icons.flag_outlined, color: theme.colorScheme.error),
                StatTile(label: tr('Inactive profiles'), value: '${st.inactive}', icon: Icons.visibility_off_outlined, color: AppColors.stone500),
                if (st.chatThreads != null)
                  StatTile(label: tr('Chats'), value: '${st.chatThreads}', icon: Icons.chat_outlined, color: _indigo),
              ]),
              const SizedBox(height: 14),
              counts('Top countries', st.topCountries),
              const SizedBox(height: 14),
              counts('Study levels', st.studyLevels),
            ],
          );
        },
      ),
    );
  }
}

const _amber = Color(0xFFD97706);
const _indigo = Color(0xFF4F46E5);
const _teal = Color(0xFF0D9488);

class _Students extends ConsumerStatefulWidget {
  const _Students({required this.stats});

  final StudentStats? stats;

  @override
  ConsumerState<_Students> createState() => _StudentsState();
}

class _StudentsState extends ConsumerState<_Students> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _refresh() => ref
    ..invalidate(adminStudentsProvider)
    ..invalidate(studentStatsProvider);

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(_studentStatusProvider);
    final filters = ref.watch(studentAdminFiltersProvider);
    final st = widget.stats;
    return PagedListView<AdminStudent>(
      provider: adminStudentsProvider,
      separator: 6,
      emptyIcon: Icons.school_outlined,
      emptyMessage: tr('No students match.'),
      header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (st != null)
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (label, n) in [
              ('Total', st.total),
              ('Verified', st.verified),
              ('Pending', st.pending),
              ('Needs info', st.needsInfo),
              ('Mentors', st.mentors),
            ])
              Chip(label: Text('${tr(label)} $n')),
          ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(
                  const Duration(milliseconds: 350),
                  () => ref.read(_studentSearchProvider.notifier).set(v.trim().isEmpty ? null : v.trim()),
                );
              },
              decoration: InputDecoration(
                hintText: tr('Search name, email, university'),
                prefixIcon: const Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Badge(
            isLabelVisible: filters.isNotEmpty,
            label: Text('${filters.length}'),
            child: IconButton.outlined(
              tooltip: tr('Filters'),
              icon: const Icon(Icons.tune),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => const _StudentFilterSheet(),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (v, l) in const [
              (null, 'All'),
              ('verified', 'Verified'),
              ('pending', 'Pending'),
              ('needs_info', 'Needs info'),
              ('prospective', 'Prospective'),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(tr(l)),
                  selected: status == v,
                  onSelected: (_) => ref.read(_studentStatusProvider.notifier).set(v),
                ),
              ),
          ]),
        ),
      ]),
      itemBuilder: (context, s) => Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          onTap: () async {
            await context.push(AppRoutes.adminStudentDetail(s.userId));
            if (mounted) _refresh();
          },
          leading: AppAvatar(name: s.name, imagePath: s.avatar),
          title: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            [
              [?s.course, ?s.university].join(' · '),
              [
                tr(studentStatusLabel(s.status)),
                if (s.mentorStatus == 'verified') tr('Mentor'),
                if (!s.isActive) tr('Inactive'),
                ?s.country,
              ].join(' · '),
            ].where((l) => l.isNotEmpty).join('\n'),
          ),
          isThreeLine: true,
          trailing: PopupMenuButton<String>(
            tooltip: tr('Actions'),
            onSelected: (a) async {
              if (await runStudentAction(context, ref, s, a)) _refresh();
            },
            itemBuilder: (_) => studentActionItems(s),
          ),
        ),
      ),
    );
  }
}

class _StudentFilterSheet extends ConsumerStatefulWidget {
  const _StudentFilterSheet();

  @override
  ConsumerState<_StudentFilterSheet> createState() => _StudentFilterSheetState();
}

class _StudentFilterSheetState extends ConsumerState<_StudentFilterSheet> {
  RefItem? _country;

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(studentAdminFiltersProvider);
    final q = ref.read(studentAdminFiltersProvider.notifier);
    Widget section(String title, String key, List<(String, String)> options, {String? fallback}) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(title), style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final (v, l) in options)
                ChoiceChip(
                  label: Text(tr(l)),
                  selected: (f[key] ?? fallback) == v,
                  onSelected: (on) => q.set(key, on && v != fallback ? v : null),
                ),
            ]),
          ]),
        );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(tr('Filters'), style: Theme.of(context).textTheme.titleLarge)),
            TextButton(
              onPressed: () {
                q.clear();
                setState(() => _country = null);
              },
              child: Text(tr('Clear filters')),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: LocationFields(
              country: _country,
              state: null,
              city: null,
              requireCountry: false,
              showDivisions: false,
              onChanged: (c, _, _) {
                setState(() => _country = c);
                q.set('countryId', c?.id);
              },
            ),
          ),
          section('Study level', 'studyLevel', [for (final l in StudentProfileFormScreen.studyLevels) (l, l)]),
          section('Mentor status', 'mentorStatus', const [
            ('verified', 'Verified'),
            ('pending', 'Pending'),
            ('rejected', 'Rejected'),
            ('inactive', 'Inactive'),
            ('none', 'Not a mentor'),
          ]),
          section('Profile', 'active', const [('true', 'Active'), ('false', 'Inactive')]),
          section('Sort by', 'sortBy', const [('joined', 'Newest'), ('name', 'Name'), ('country', 'Country'), ('status', 'Status')], fallback: 'joined'),
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Show results'))),
        ]),
      ),
    );
  }
}

class _Reports extends ConsumerWidget {
  const _Reports();

  Future<void> _resolve(BuildContext context, WidgetRef ref, StudentReport r, {required bool dismiss}) async {
    final note = await showReasonDialog(
      context,
      title: dismiss ? 'Dismiss report' : 'Mark as reviewed',
      message: tr('Optional note for the record.'),
      confirmLabel: dismiss ? 'Dismiss' : 'Reviewed',
      maxLength: 1000,
    );
    if (note == null || !context.mounted) return;
    var deactivate = false;
    if (!dismiss && r.target != null) {
      deactivate = await confirmAction(
        context,
        title: tr('Deactivate ${r.target}?'),
        message: tr('Also hide the reported student from Student Connect?'),
        confirmLabel: tr('Deactivate'),
        destructive: true,
      );
    }
    try {
      await ref.read(adminStudentsRepositoryProvider).resolveReport(r.id, dismiss: dismiss, note: note, deactivateTarget: deactivate);
      ref
        ..invalidate(studentReportsProvider)
        ..invalidate(studentStatsProvider);
      if (context.mounted) context.showSnack(tr('Report updated'));
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(_reportStatusProvider);
    return PagedListView<StudentReport>(
      provider: studentReportsProvider,
      emptyIcon: Icons.flag_outlined,
      emptyMessage: tr('No reports.'),
      header: Wrap(spacing: 6, children: [
        for (final (v, l) in const [(null, 'All'), ('open', 'Open'), ('reviewed', 'Reviewed'), ('dismissed', 'Dismissed')])
          ChoiceChip(label: Text(tr(l)), selected: status == v, onSelected: (_) => ref.read(_reportStatusProvider.notifier).set(v)),
      ]),
      itemBuilder: (context, r) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text(
                  tr('${r.reporter ?? 'Someone'} reported ${r.target ?? 'a student'}'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              SmallBadge(r.status),
            ]),
            Text(
              ['Reason: ${r.reason.replaceAll('_', ' ')}', if (r.createdAt != null) timeAgo(r.createdAt!)].join(' · '),
            ),
            if (r.messagePreview != null) Text(tr('“${r.messagePreview}”'), style: const TextStyle(fontStyle: FontStyle.italic)),
            if (r.adminNote != null) Text(tr('Note: ${r.adminNote}')),
            Wrap(spacing: 4, children: [
              if (r.messageThreadId != null)
                TextButton.icon(
                  icon: const Icon(Icons.forum_outlined, size: 18),
                  label: Text(tr('View conversation')),
                  onPressed: () => context.push(AppRoutes.adminModerationChat(r.messageThreadId!), extra: r),
                ),
              if (r.targetUserId != null)
                TextButton.icon(
                  icon: const Icon(Icons.person_outline, size: 18),
                  label: Text(tr('View student')),
                  onPressed: () => context.push(AppRoutes.adminStudentDetail(r.targetUserId!)),
                ),
            ]),
            if (r.status == 'open')
              Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
                TextButton(onPressed: () => _resolve(context, ref, r, dismiss: true), child: Text(tr('Dismiss'))),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                  onPressed: () => _resolve(context, ref, r, dismiss: false),
                  child: Text(tr('Reviewed')),
                ),
              ]),
          ]),
        ),
      ),
    );
  }
}
