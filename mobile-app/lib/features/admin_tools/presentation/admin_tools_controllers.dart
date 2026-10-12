import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/json_utils.dart';
import '../../../core/widgets/paged_list.dart';
import '../../admin_dashboard/domain/entities/admin_entities.dart';
import '../../community/domain/entities/community.dart';
import '../data/admin_tools_repository.dart';

/// A search term + one optional filter value, shared by the admin lists.
typedef AdminFilter = ({String search, String? filter});

class AdminFilterController extends Notifier<AdminFilter> {
  @override
  AdminFilter build() => (search: '', filter: null);

  void setSearch(String v) => state = (search: v.trim(), filter: state.filter);

  void setFilter(String? v) => state = (search: state.search, filter: v);
}

final userFilterProvider = NotifierProvider<AdminFilterController, AdminFilter>(AdminFilterController.new);

/// Extra query params set from a filter sheet (kept while switching tabs).
class MapFilterController extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => const {};

  /// Sets (or with null / empty removes) one filter.
  void set(String key, String? value) {
    final next = Map.of(state);
    value == null || value.isEmpty ? next.remove(key) : next[key] = value;
    state = next;
  }

  void clear() => state = const {};
}

/// Users: `role`, `joined`, `sortBy`.
final userSheetFiltersProvider = NotifierProvider<MapFilterController, Map<String, String>>(MapFilterController.new);

/// Audit log: `action`, `resource`, `actorId`, `dateFrom`, `dateTo`.
final auditFiltersProvider = NotifierProvider<MapFilterController, Map<String, String>>(MapFilterController.new);

final auditFacetsProvider = FutureProvider.autoDispose<AuditFacets>(
  (ref) => ref.watch(adminToolsRepositoryProvider).auditFacets(),
);

final adminUserDetailProvider = FutureProvider.autoDispose.family<AdminUserDetail, String>(
  (ref, id) => ref.watch(adminToolsRepositoryProvider).userDetail(id),
);

final adminUserActivityProvider = FutureProvider.autoDispose.family<List<AuditLogEntry>, String>(
  (ref, id) => ref.watch(adminToolsRepositoryProvider).userActivity(id),
);

/// Analytics period: a preset (`7d`, `30d`, `90d`, `12m`) or a custom range.
typedef AnalyticsRange = ({String preset, DateTime? from, DateTime? to, String granularity});

class AnalyticsRangeController extends Notifier<AnalyticsRange> {
  @override
  AnalyticsRange build() => (preset: '30d', from: null, to: null, granularity: 'daily');

  void setPreset(String preset) => state = (
        preset: preset,
        from: null,
        to: null,
        granularity: switch (preset) {
          '12m' => 'monthly',
          '90d' => 'weekly',
          _ => 'daily',
        },
      );

  void setCustom(DateTime from, DateTime to) => state = (
        preset: 'custom',
        from: from,
        to: to,
        granularity: to.difference(from).inDays > 120
            ? 'monthly'
            : to.difference(from).inDays > 45
                ? 'weekly'
                : 'daily',
      );

  void setGranularity(String g) => state = (preset: state.preset, from: state.from, to: state.to, granularity: g);

  /// The `from` / `to` dates (YYYY-MM-DD) to send.
  static (String, String) dates(AnalyticsRange r, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final end = r.to ?? today;
    final start = r.from ??
        switch (r.preset) {
          '7d' => end.subtract(const Duration(days: 6)),
          '90d' => end.subtract(const Duration(days: 89)),
          '12m' => DateTime(end.year - 1, end.month, end.day + 1),
          _ => end.subtract(const Duration(days: 29)),
        };
    String f(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return (f(start), f(end));
  }
}

final analyticsRangeProvider =
    NotifierProvider<AnalyticsRangeController, AnalyticsRange>(AnalyticsRangeController.new);

final analyticsProvider = FutureProvider.autoDispose<AnalyticsOverview>((ref) {
  final r = ref.watch(analyticsRangeProvider);
  final (from, to) = AnalyticsRangeController.dates(r);
  return ref.watch(adminToolsRepositoryProvider).analytics(from: from, to: to, granularity: r.granularity);
});

/// Admin Community tab filters (kept while switching tabs).
class AdminCommunityQueryController extends Notifier<AdminCommunityQuery> {
  @override
  AdminCommunityQuery build() => const AdminCommunityQuery();

  void update(AdminCommunityQuery Function(AdminCommunityQuery q) change) => state = change(state);

  void reset() => state = const AdminCommunityQuery();
}

final adminCommunityQueryProvider =
    NotifierProvider<AdminCommunityQueryController, AdminCommunityQuery>(AdminCommunityQueryController.new);

final communityStatsProvider = FutureProvider.autoDispose<CommunityStats>(
  (ref) => ref.watch(adminToolsRepositoryProvider).communityStats(),
);

class AdminUsersController extends PagedController<AdminUser> {
  late AdminFilter _f;
  late Map<String, String> _extra;

  AdminToolsRepository get _repo => ref.read(adminToolsRepositoryProvider);

  @override
  Future<Paged<AdminUser>> build() {
    _f = ref.watch(userFilterProvider);
    _extra = ref.watch(userSheetFiltersProvider);
    return fetchPage(1);
  }

  @override
  Future<Paged<AdminUser>> fetchPage(int page) =>
      _repo.users(page: page, search: _f.search, status: _f.filter, filters: _extra);

  /// Reflects a completed `runUserAction` in the loaded rows.
  void applied(AdminUser u, String action) => updateItems((items) => [
        for (final i in items)
          if (i.id != u.id)
            i
          else if (action != 'delete')
            switch (action) {
              'block' => i.copyWith(isBlocked: true),
              'unblock' => i.copyWith(isBlocked: false),
              'trust' => i.copyWith(isTrusted: true),
              'untrust' => i.copyWith(isTrusted: false),
              _ => i,
            },
      ]);
}

final adminUsersProvider =
    AsyncNotifierProvider.autoDispose<AdminUsersController, Paged<AdminUser>>(AdminUsersController.new);

class AdminCommunitiesController extends PagedController<Community> {
  late AdminCommunityQuery _q;

  @override
  Future<Paged<Community>> build() {
    _q = ref.watch(adminCommunityQueryProvider);
    return fetchPage(1);
  }

  @override
  Future<Paged<Community>> fetchPage(int page) =>
      ref.read(adminToolsRepositoryProvider).communities(page: page, query: _q);
}

final adminCommunitiesProvider = AsyncNotifierProvider.autoDispose<AdminCommunitiesController,
    Paged<Community>>(AdminCommunitiesController.new);

class AuditLogController extends PagedController<AuditLogEntry> {
  late Map<String, String> _filters;

  @override
  Future<Paged<AuditLogEntry>> build() {
    _filters = ref.watch(auditFiltersProvider);
    return fetchPage(1);
  }

  @override
  Future<Paged<AuditLogEntry>> fetchPage(int page) =>
      ref.read(adminToolsRepositoryProvider).auditLogs(page: page, filters: _filters);
}

final auditLogProvider =
    AsyncNotifierProvider.autoDispose<AuditLogController, Paged<AuditLogEntry>>(AuditLogController.new);
