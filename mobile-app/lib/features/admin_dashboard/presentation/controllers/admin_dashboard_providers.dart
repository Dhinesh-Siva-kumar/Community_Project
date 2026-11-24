import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../community/data/community_socket.dart';

import '../../../notifications/presentation/notifications_providers.dart';
import '../../data/repositories/admin_dashboard_repository_impl.dart';
import '../../domain/entities/admin_entities.dart';

// Auto-disposed: dashboard data lives only while the admin shell is shown.

final adminStatsProvider = FutureProvider.autoDispose<AdminStats>(
  (ref) => ref.watch(adminDashboardRepositoryProvider).getStats(),
);

final communityAnalyticsProvider = FutureProvider.autoDispose<CommunityAnalytics>(
  (ref) => ref.watch(adminDashboardRepositoryProvider).getCommunityAnalytics(),
);

final recentAuditLogsProvider = FutureProvider.autoDispose<List<AuditLogEntry>>(
  (ref) => ref.watch(adminDashboardRepositoryProvider).getRecentAuditLogs(),
);

/// Red dot on the Approval tab. Never fails (failed queues count as 0).
///
/// Post submissions and reviews arrive live over the community socket (admin
/// sockets only), so the dot updates without a pull-to-refresh.
final approvalPendingCountProvider = FutureProvider.autoDispose<int>((ref) {
  final socket = ref.read(communitySocketProvider);
  Timer? debounce;
  void changed([Object? _]) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 600), ref.invalidateSelf);
  }

  final subs = [
    socket.postPending.listen(changed),
    socket.postStatus.listen(changed),
    socket.reconnections.listen(changed),
  ];
  ref.onDispose(() {
    debounce?.cancel();
    for (final s in subs) {
      unawaited(s.cancel());
    }
  });
  return ref.watch(adminDashboardRepositoryProvider).getPendingApprovalTotal();
});

class ChartRangeController extends Notifier<ChartRange> {
  @override
  ChartRange build() => ChartRange.d7;

  void select(ChartRange range) => state = range;
}

final chartRangeProvider =
    NotifierProvider.autoDispose<ChartRangeController, ChartRange>(ChartRangeController.new);

/// Clock for the chart window; overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final growthChartProvider = FutureProvider.autoDispose<GrowthChart>((ref) {
  final range = ref.watch(chartRangeProvider);
  final now = ref.watch(clockProvider)();
  final today = DateTime(now.year, now.month, now.day);
  return ref.watch(adminDashboardRepositoryProvider).getGrowth(
        from: today.subtract(Duration(days: range.daysBack)),
        to: today,
      );
});

/// Recent Activity filter: null = all types.
class ActivityFilterController extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? type) => state = type;
}

final activityFilterProvider =
    NotifierProvider.autoDispose<ActivityFilterController, String?>(ActivityFilterController.new);

/// Pull-to-refresh for the admin dashboard. Never throws.
Future<void> refreshAdminDashboard(WidgetRef ref) async {
  ref.invalidate(unreadNotificationCountProvider);
  ref.invalidate(approvalPendingCountProvider);
  await Future.wait<void>([
    ref.refresh(adminStatsProvider.future).then<void>((_) {}, onError: (_) {}),
    ref.refresh(growthChartProvider.future).then<void>((_) {}, onError: (_) {}),
    ref.refresh(communityAnalyticsProvider.future).then<void>((_) {}, onError: (_) {}),
    ref.refresh(recentAuditLogsProvider.future).then<void>((_) {}, onError: (_) {}),
  ]);
}
