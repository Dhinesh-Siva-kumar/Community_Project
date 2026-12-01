import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/async_section.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/entities/admin_entities.dart';
import '../audit_format.dart';
import '../controllers/admin_dashboard_providers.dart';

/// "Recent Activity": filter chips by type, items grouped by day.
class RecentActivitySection extends ConsumerWidget {
  const RecentActivitySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminStatsProvider);
    final filter = ref.watch(activityFilterProvider);
    if (stats.hasValue && stats.requireValue.recentActivity.isEmpty) return const SizedBox.shrink();

    return SectionCard(
      title: tr('Recent Activity'),
      icon: Icons.timeline,
      child: AsyncSection(
        value: stats,
        onRetry: () => ref.invalidate(adminStatsProvider),
        data: (s) {
          final items = s.recentActivity;
          final counts = <String, int>{};
          for (final a in items) {
            counts[a.type] = (counts[a.type] ?? 0) + 1;
          }
          final types = AuditFormat.activityTypes.where(counts.containsKey).toList();
          final shown = filter == null ? items : items.where((a) => a.type == filter).toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _chip(ref, 'All ${items.length}', selected: filter == null, type: null),
                    for (final t in types)
                      _chip(
                        ref,
                        '${AuditFormat.activityLabel(t)} ${counts[t]}',
                        selected: filter == t,
                        type: t,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ..._grouped(context, shown),
            ],
          );
        },
      ),
    );
  }

  Widget _chip(WidgetRef ref, String label, {required bool selected, required String? type}) =>
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          onSelected: (_) => ref.read(activityFilterProvider.notifier).select(type),
        ),
      );

  List<Widget> _grouped(BuildContext context, List<ActivityItem> items) {
    final theme = Theme.of(context);
    String? lastGroup;
    return [
      for (final a in items) ...[
        if (a.createdAt != null && dayGroupLabel(a.createdAt!) != lastGroup)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              lastGroup = dayGroupLabel(a.createdAt!),
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: AuditFormat.activityColor(a.type).withValues(alpha: 0.15),
            child: Icon(AuditFormat.activityIcon(a.type), size: 16, color: AuditFormat.activityColor(a.type)),
          ),
          title: Text(a.message, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: a.createdAt == null ? null : Text(timeAgo(a.createdAt!)),
        ),
      ],
    ];
  }
}

/// "Recent Admin Actions": the last five audit-log entries.
class AdminActionsSection extends ConsumerWidget {
  const AdminActionsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The audit trail is Super Admin only, on the server too.
    if (!(ref.watch(currentUserProvider)?.isSuperAdmin ?? false)) return const SizedBox.shrink();
    final logs = ref.watch(recentAuditLogsProvider);
    if (logs.hasValue && logs.requireValue.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return SectionCard(
      title: tr('Recent Admin Actions'),
      icon: Icons.history,
      action: TextButton(
        onPressed: () => context.push(AppRoutes.adminAuditLog),
        child: Text(tr('Full log')),
      ),
      child: AsyncSection(
        value: logs,
        onRetry: () => ref.invalidate(recentAuditLogsProvider),
        data: (list) => Column(
          children: [
            for (final log in list)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: AppAvatar(name: log.actor?.name ?? 'System', imagePath: log.actor?.avatar, size: 36),
                title: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: log.actor?.name ?? 'System',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const TextSpan(text: '  '),
                      TextSpan(
                        text: AuditFormat.titleCaseCode(log.action),
                        style: TextStyle(color: AuditFormat.actionColor(log.action)),
                      ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [
                    if (AuditFormat.target(log).isNotEmpty) AuditFormat.target(log),
                    log.createdAt == null ? '—' : timeAgo(log.createdAt!),
                  ].join(' · '),
                  maxLines: 2,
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
