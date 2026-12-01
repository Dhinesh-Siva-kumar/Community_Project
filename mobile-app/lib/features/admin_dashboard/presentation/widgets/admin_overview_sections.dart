import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/roles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/async_section.dart';
import '../../../../core/widgets/dashboard_hero.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/stat_tile.dart';
import '../../../../core/widgets/two_column_grid.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/entities/admin_entities.dart';
import '../controllers/admin_dashboard_providers.dart';

/// Greeting, "Administrator" chip, status pills and the latest sign-up.
class AdminHero extends ConsumerWidget {
  const AdminHero({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final stats = ref.watch(adminStatsProvider).value;
    final chart = ref.watch(growthChartProvider).value;
    final newest = stats?.newestUsers.firstOrNull;

    return DashboardHero(
      name: user == null ? 'Admin' : firstName(user.displayName, user.userName),
      subtitle: tr("Here's how the community is doing today."),
      badge: roleLabel(user?.role ?? 'ADMIN'),
      children: [
        if (stats != null) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              HeroPill(
                icon: Icons.bolt_rounded,
                label: tr('${stats.activeToday} active today'),
                onTap: () => context.push(AppRoutes.adminAnalytics),
              ),
              HeroPill(
                icon: stats.pendingTotal > 0 ? Icons.pending_actions : Icons.task_alt,
                label: stats.pendingTotal > 0
                    ? '${stats.pendingTotal} awaiting review'
                    : 'All caught up',
                onTap: () => context.go(AppRoutes.adminApproval),
              ),
              if (chart != null)
                HeroPill(
                  icon: Icons.event_available_outlined,
                  label: tr('${chart.eventsUpcoming} upcoming events'),
                  onTap: () => context.push(AppRoutes.adminEvents),
                ),
            ],
          ),
        ],
        if (newest != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              AppAvatar(name: newest.name, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  [
                    'Latest to join: ${newest.name}',
                    if (newest.createdAt != null) timeAgo(newest.createdAt!),
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// "Platform Overview" totals (6 tiles).
class TotalsGrid extends ConsumerWidget {
  const TotalsGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminStatsProvider);
    return SectionCard(
      title: tr('Platform Overview'),
      icon: Icons.dashboard_outlined,
      child: AsyncSection(
        value: stats,
        skeletonHeight: 200,
        onRetry: () => ref.invalidate(adminStatsProvider),
        data: (s) => TwoColumnGrid(
          children: [
            StatTile(
              label: tr('Users'),
              value: '${s.totalUsers}',
              icon: Icons.people_outline,
              color: const Color(0xFF2563EB),
              onTap: () => context.go(AppRoutes.adminUsers),
            ),
            StatTile(
              label: tr('Communities'),
              value: '${s.totalCommunities}',
              icon: Icons.groups_outlined,
              color: const Color(0xFF4F46E5),
              onTap: () => context.go(AppRoutes.adminCommunity),
            ),
            StatTile(
              label: tr('Events'),
              value: '${s.totalEvents}',
              icon: Icons.event_outlined,
              color: const Color(0xFF0284C7),
              onTap: () => context.push(AppRoutes.adminEvents),
            ),
            StatTile(
              label: tr('Jobs'),
              value: '${s.totalJobs}',
              icon: Icons.work_outline,
              color: const Color(0xFF16A34A),
              onTap: () => context.push(AppRoutes.adminJobs),
            ),
            StatTile(
              label: tr('Businesses'),
              value: '${s.totalBusinesses}',
              icon: Icons.storefront_outlined,
              color: const Color(0xFFE11D48),
              onTap: () => context.push(AppRoutes.adminBusiness),
            ),
            StatTile(
              label: tr('Students'),
              value: '${s.totalStudents}',
              icon: Icons.school_outlined,
              color: const Color(0xFFEA580C),
              onTap: () => context.push(AppRoutes.adminStudents),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Needs Attention" — one row per approval queue.
class NeedsAttentionSection extends ConsumerWidget {
  const NeedsAttentionSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminStatsProvider);
    final total = stats.value?.pendingTotal;
    return SectionCard(
      title: tr('Needs Attention'),
      subtitle: total == null ? null : (total > 0 ? '$total awaiting review' : 'All queues are clear'),
      icon: Icons.notification_important_outlined,
      iconColor: AppColors.error,
      child: AsyncSection(
        value: stats,
        skeletonHeight: 200,
        onRetry: () => ref.invalidate(adminStatsProvider),
        data: (s) => Column(
          children: [
            for (final (label, icon, count, tab) in [
              ('Communities', Icons.groups_outlined, s.pendingCommunityApproval, 'communities'),
              ('Businesses', Icons.storefront_outlined, s.pendingBusinessVerification, 'business'),
              ('Jobs', Icons.work_outline, s.pendingJobApproval, 'jobs'),
              ('Posts', Icons.article_outlined, s.pendingPosts, 'posts'),
              ('Events', Icons.event_outlined, s.pendingEventApproval, 'events'),
              ('Students', Icons.school_outlined, s.pendingStudentVerification, 'students'),
            ])
              _QueueRow(label: label, icon: icon, count: count, tab: tab),
          ],
        ),
      ),
    );
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({required this.label, required this.icon, required this.count, required this.tab});

  final String label;
  final IconData icon;
  final int count;

  /// Approval tab to open (`?tab=`).
  final String tab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pending = count > 0;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(icon, color: pending ? AppColors.primaryDarker : theme.colorScheme.onSurfaceVariant),
      title: Text(tr('$label pending')),
      subtitle: Text(pending ? '$count awaiting review' : 'All clear'),
      trailing: pending
          ? FilledButton.tonal(
              style: FilledButton.styleFrom(
                minimumSize: const Size(72, 34),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              onPressed: () => context.go(AppRoutes.adminApprovalTab(tab)),
              child: Text(tr('Review')),
            )
          : const Icon(Icons.check_circle, color: AppColors.success),
    );
  }
}

/// Four shortcuts, same as the web dashboard.
class QuickActions extends StatelessWidget {
  const QuickActions({super.key});

  @override
  Widget build(BuildContext context) {
    final actions = [
      ('Create Community', Icons.add_circle_outline, () => context.go(AppRoutes.adminCommunity)),
      ('Review Pending Posts', Icons.fact_check_outlined, () => context.go(AppRoutes.adminApproval)),
      ('Manage Users', Icons.manage_accounts_outlined, () => context.go(AppRoutes.adminUsers)),
      ('Business Listings', Icons.storefront_outlined, () => context.push(AppRoutes.adminBusiness)),
    ];
    return SectionCard(
      title: tr('Quick Actions'),
      icon: Icons.flash_on_outlined,
      child: TwoColumnGrid(
        children: [
          for (final (label, icon, onTap) in actions)
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 64),
                padding: const EdgeInsets.all(10),
                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              onPressed: onTap,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: AppColors.primaryDarker),
                  const SizedBox(height: 4),
                  Text(label, textAlign: TextAlign.center),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The three newest sign-ups.
class NewMembersCard extends ConsumerWidget {
  const NewMembersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminStatsProvider);
    final theme = Theme.of(context);
    return SectionCard(
      title: tr('New Members'),
      icon: Icons.person_add_alt_outlined,
      action: TextButton(
        onPressed: () => context.go(AppRoutes.adminUsers),
        child: Text(tr('View all')),
      ),
      child: AsyncSection(
        value: stats,
        onRetry: () => ref.invalidate(adminStatsProvider),
        data: (s) => s.newestUsers.isEmpty
            ? EmptyHint(message: tr('No new members yet.'), icon: Icons.person_outline)
            : Column(
                children: [
                  for (final m in s.newestUsers)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: AppAvatar(name: m.name, size: 36),
                      title: Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        [
                          '@${m.userName}',
                          if (m.createdAt != null) 'joined ${timeAgo(m.createdAt!)}',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// "Platform at a glance" — ratios derived from stats, chart and community analytics.
class PlatformGlanceGrid extends ConsumerWidget {
  const PlatformGlanceGrid({super.key});

  /// Web `pct()`: rounded percentage, 0 when there is no total.
  static int pct(int part, int total) => total <= 0 ? 0 : (part * 100 / total).round();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminStatsProvider);
    final chart = ref.watch(growthChartProvider).value;
    final communities = ref.watch(communityAnalyticsProvider).value;

    return SectionCard(
      title: tr('Platform at a glance'),
      icon: Icons.speed_outlined,
      child: AsyncSection(
        value: stats,
        skeletonHeight: 200,
        onRetry: () => ref.invalidate(adminStatsProvider),
        data: (AdminStats s) => TwoColumnGrid(
          children: [
            StatTile(
              label: tr('Active today'),
              value: '${s.activeToday}',
              caption: tr('${s.activeWeek} this week'),
              icon: Icons.bolt_rounded,
              color: const Color(0xFFF59E0B),
            ),
            StatTile(
              label: tr('Monthly active'),
              value: '${pct(s.activeMonth, s.totalUsers)}%',
              caption: tr('${s.activeMonth} of ${s.totalUsers}'),
              icon: Icons.trending_up,
              color: const Color(0xFF2563EB),
            ),
            StatTile(
              label: tr('Upcoming events'),
              value: chart == null ? '–' : '${chart.eventsUpcoming}',
              caption: chart == null ? null : '${chart.eventsPast30d} in past 30d',
              icon: Icons.event_available_outlined,
              color: const Color(0xFF7C3AED),
            ),
            StatTile(
              label: tr('Avg members'),
              value: communities == null || communities.total == 0
                  ? '–'
                  : '${(communities.totalMembers / communities.total).round()}',
              caption: tr('per community'),
              icon: Icons.groups_outlined,
              color: const Color(0xFF4F46E5),
            ),
            StatTile(
              label: tr('Active businesses'),
              value: chart == null ? '–' : '${pct(chart.businessActive, chart.businessTotal)}%',
              caption: chart == null ? null : '${chart.businessActive} of ${chart.businessTotal}',
              icon: Icons.storefront_outlined,
              color: const Color(0xFFE11D48),
            ),
            StatTile(
              label: tr('Open jobs'),
              value: chart == null ? '–' : '${pct(chart.jobActive, chart.jobTotal)}%',
              caption: chart == null ? null : '${chart.jobActive} of ${chart.jobTotal}',
              icon: Icons.work_outline,
              color: const Color(0xFF16A34A),
            ),
          ],
        ),
      ),
    );
  }
}
