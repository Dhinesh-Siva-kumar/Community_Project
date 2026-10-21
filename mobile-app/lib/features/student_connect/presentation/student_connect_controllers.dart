import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/json_utils.dart';
import '../../../core/widgets/paged_list.dart';
import '../data/student_connect_repository.dart';

final myStudentProfileProvider = FutureProvider.autoDispose<StudentProfile?>(
  (ref) => ref.watch(studentConnectRepositoryProvider).me(),
);

typedef StudentSearch = ({String q, bool mentorOnly, bool verifiedOnly, Map<String, String> filters});

class StudentSearchController extends Notifier<StudentSearch> {
  @override
  StudentSearch build() => (q: '', mentorOnly: false, verifiedOnly: false, filters: const {});

  void _set({String? q, bool? mentorOnly, bool? verifiedOnly, Map<String, String>? filters}) => state = (
        q: q ?? state.q,
        mentorOnly: mentorOnly ?? state.mentorOnly,
        verifiedOnly: verifiedOnly ?? state.verifiedOnly,
        filters: filters ?? state.filters,
      );

  void setQuery(String q) => _set(q: q.trim());

  void setMentorOnly(bool v) => _set(mentorOnly: v);

  void setVerifiedOnly(bool v) => _set(verifiedOnly: v);

  /// Sets (or with null removes) one advanced filter.
  void setFilter(String key, String? value) {
    final next = Map.of(state.filters);
    value == null || value.isEmpty ? next.remove(key) : next[key] = value;
    _set(filters: next);
  }

  void clearFilters() => _set(filters: const {});
}

final studentSearchProvider =
    NotifierProvider<StudentSearchController, StudentSearch>(StudentSearchController.new);

class DiscoverController extends PagedController<StudentProfile> {
  late StudentSearch _s;

  @override
  Future<Paged<StudentProfile>> build() {
    _s = ref.watch(studentSearchProvider);
    return fetchPage(1);
  }

  @override
  Future<Paged<StudentProfile>> fetchPage(int page) => ref
      .read(studentConnectRepositoryProvider)
      .search(page: page, q: _s.q, mentorOnly: _s.mentorOnly, verifiedOnly: _s.verifiedOnly, filters: _s.filters);

  void setSaved(String userId, bool saved) => updateItems(
        (items) => [for (final p in items) p.userId == userId ? p.withSaved(saved) : p],
      );
}

final discoverProvider =
    AsyncNotifierProvider.autoDispose<DiscoverController, Paged<StudentProfile>>(DiscoverController.new);

final studentRequestsProvider = FutureProvider.autoDispose<StudentRequests>(
  (ref) => ref.watch(studentConnectRepositoryProvider).requests(),
);

final studentConnectionsProvider = FutureProvider.autoDispose<List<StudentConnection>>(
  (ref) => ref.watch(studentConnectRepositoryProvider).connections(),
);

final savedStudentsProvider = FutureProvider.autoDispose<List<StudentProfile>>(
  (ref) => ref.watch(studentConnectRepositoryProvider).saved(),
);

final studentProfileProvider = FutureProvider.autoDispose.family<StudentProfile, String>(
  (ref, userId) => ref.watch(studentConnectRepositoryProvider).profile(userId),
);
