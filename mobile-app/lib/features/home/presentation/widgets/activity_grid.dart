import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/page_accent.dart';
import '../../../../core/widgets/async_section.dart';
import '../controllers/home_providers.dart';

/// "Your Activity" — four tappable counters in one compact row, each in its
/// section's accent colour (Community amber, Business teal, Events violet,
/// Jobs indigo).
class ActivityGrid extends ConsumerWidget {
  const ActivityGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(userActivityStatsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('Your Activity'),
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Icon(Icons.insights_rounded, size: 20, color: scheme.onSurfaceVariant),
            ],
          ),
          const SizedBox(height: 10),
          AsyncSection(
            value: stats,
            skeletonHeight: 96,
            onRetry: () => ref.invalidate(userActivityStatsProvider),
            data: (s) => Row(
              children: [
                _Stat(
                  label: tr('Communities'),
                  value: s.joinedCommunities,
                  icon: Icons.groups_rounded,
                  accent: PageAccent.community,
                  onTap: () => context.go(AppRoutes.community),
                ),
                _Stat(
                  label: tr('Businesses'),
                  value: s.userBusinesses,
                  icon: Icons.storefront_rounded,
                  accent: PageAccent.business,
                  onTap: () => context.go(AppRoutes.business),
                ),
                _Stat(
                  label: tr('Events'),
                  value: s.userEvents,
                  icon: Icons.event_rounded,
                  accent: PageAccent.events,
                  onTap: () => context.push(AppRoutes.events),
                ),
                _Stat(
                  label: tr('Jobs'),
                  value: s.userJobs,
                  icon: Icons.work_rounded,
                  accent: PageAccent.jobs,
                  onTap: () => context.go(AppRoutes.jobs),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tinted icon, big count, small label — one quarter of the row.
class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final int value;
  final IconData icon;
  final PageAccent accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = accent.of(context);
    return Expanded(
      child: Semantics(
        button: true,
        label: '$value $label',
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: accent.softOf(context), borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, size: 22, color: color),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$value',
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, height: 1.1),
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
