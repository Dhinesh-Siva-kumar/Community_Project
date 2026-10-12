import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/widgets/async_section.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/stat_tile.dart';
import '../../../../core/widgets/two_column_grid.dart';
import '../controllers/home_providers.dart';

/// "Your Activity" — 2×2 counters, same colours as the web dashboard.
class ActivityGrid extends ConsumerWidget {
  const ActivityGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(userActivityStatsProvider);
    return SectionCard(
      title: tr('Your Activity'),
      icon: Icons.insights_outlined,
      child: AsyncSection(
        value: stats,
        skeletonHeight: 140,
        onRetry: () => ref.invalidate(userActivityStatsProvider),
        data: (s) => TwoColumnGrid(
          children: [
            StatTile(
              label: tr('Communities'),
              value: '${s.joinedCommunities}',
              icon: Icons.groups_outlined,
              color: const Color(0xFF16A34A),
              onTap: () => context.go(AppRoutes.community),
            ),
            StatTile(
              label: tr('Businesses'),
              value: '${s.userBusinesses}',
              icon: Icons.storefront_outlined,
              color: const Color(0xFF2563EB),
              onTap: () => context.go(AppRoutes.business),
            ),
            StatTile(
              label: tr('Events'),
              value: '${s.userEvents}',
              icon: Icons.event_outlined,
              color: const Color(0xFF7C3AED),
              onTap: () => context.push(AppRoutes.events),
            ),
            StatTile(
              label: tr('Jobs'),
              value: '${s.userJobs}',
              icon: Icons.work_outline,
              color: const Color(0xFF0D9488),
              onTap: () => context.go(AppRoutes.jobs),
            ),
          ],
        ),
      ),
    );
  }
}
