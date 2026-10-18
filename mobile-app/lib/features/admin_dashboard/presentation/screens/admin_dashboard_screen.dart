import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/dashboard_list_view.dart';
import '../controllers/admin_dashboard_providers.dart';
import '../widgets/admin_activity_sections.dart';
import '../widgets/admin_overview_sections.dart';
import '../widgets/growth_chart_card.dart';

/// Admin landing tab — mirrors the web `/admin/dashboard` in one column.
class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () => refreshAdminDashboard(ref),
      child: const DashboardListView(
        children: [
          AdminHero(),
          TotalsGrid(),
          NeedsAttentionSection(),
          QuickActions(),
          NewMembersCard(),
          GrowthChartCard(),
          PlatformGlanceGrid(),
          RecentActivitySection(),
          AdminActionsSection(),
        ],
      ),
    );
  }
}
