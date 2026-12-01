import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/dashboard_list_view.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../core/widgets/two_column_grid.dart';
import '../../admin_dashboard/domain/entities/admin_entities.dart';
import '../../admin_dashboard/presentation/audit_format.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../data/admin_tools_repository.dart';
import 'admin_tools_controllers.dart';

const _indigo = Color(0xFF4F46E5);
const _teal = Color(0xFF0D9488);
const _rose = Color(0xFFE11D48);

// ── Analytics ───────────────────────────────────────────────────────────────

/// The web Analytics page: period + granularity, active users, retention,
/// growth and engagement charts, country split, jobs and business totals.
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  Future<void> _custom(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final r = ref.read(analyticsRangeProvider);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDateRange: r.from == null ? null : DateTimeRange(start: r.from!, end: r.to!),
    );
    if (picked != null) ref.read(analyticsRangeProvider.notifier).setCustom(picked.start, picked.end);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(analyticsRangeProvider);
    final n = ref.read(analyticsRangeProvider.notifier);
    final data = ref.watch(analyticsProvider);
    final (from, to) = AnalyticsRangeController.dates(r);
    final fmt = DateFormat.yMMMd();

    return Scaffold(
      appBar: AppBar(title: Text(tr('Analytics'))),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(analyticsProvider.future),
          child: DashboardListView(
            children: [
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final (v, l) in const [('7d', '7 days'), ('30d', '30 days'), ('90d', '90 days'), ('12m', '12 months')])
                  ChoiceChip(label: Text(tr(l)), selected: r.preset == v, onSelected: (_) => n.setPreset(v)),
                ChoiceChip(
                  avatar: const Icon(Icons.date_range, size: 18),
                  label: Text(tr('Custom')),
                  selected: r.preset == 'custom',
                  onSelected: (_) => _custom(context, ref),
                ),
              ]),
              const SizedBox(height: 6),
              Text(
                '${fmt.format(DateTime.parse(from))} – ${fmt.format(DateTime.parse(to))}',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final g in const ['daily', 'weekly', 'monthly', 'yearly'])
                  ChoiceChip(
                    label: Text(tr('${g[0].toUpperCase()}${g.substring(1)}')),
                    selected: r.granularity == g,
                    onSelected: (_) => n.setGranularity(g),
                  ),
              ]),
              const SizedBox(height: 14),
              AsyncSection<AnalyticsOverview>(
                value: data,
                skeletonHeight: 320,
                onRetry: () => ref.invalidate(analyticsProvider),
                data: (a) => _AnalyticsBody(a: a),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnalyticsBody extends StatelessWidget {
  const _AnalyticsBody({required this.a});

  final AnalyticsOverview a;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxCountry = a.countries.fold<int>(1, (m, c) => math.max(m, c.count));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TwoColumnGrid(children: [
        StatTile(label: tr('Active today'), value: '${a.activeToday}', icon: Icons.bolt, color: AppColors.primaryDarker),
        StatTile(label: tr('Active this week'), value: '${a.activeWeek}', icon: Icons.date_range, color: _indigo),
        StatTile(label: tr('Active this month'), value: '${a.activeMonth}', icon: Icons.calendar_month, color: _teal),
        StatTile(
          label: tr('Retention'),
          value: '${a.retentionRate.toStringAsFixed(a.retentionRate % 1 == 0 ? 0 : 1)}%',
          caption: tr('${a.retentionReturned} of ${a.retentionEligible} returned'),
          icon: Icons.replay,
          color: AppColors.success,
        ),
      ]),
      const SizedBox(height: 14),
      SectionCard(
        title: tr('User growth'),
        icon: Icons.group_add_outlined,
        subtitle: tr('${AnalyticsOverview.sum(a.userGrowth)} new members'),
        child: SeriesChart(series: [('New users', AppColors.primaryDarker, a.userGrowth)]),
      ),
      const SizedBox(height: 14),
      SectionCard(
        title: tr('Community engagement'),
        icon: Icons.forum_outlined,
        child: SeriesChart(series: [
          ('Posts', _indigo, a.posts),
          ('Comments', _teal, a.comments),
          ('Reactions', _rose, a.reactions),
        ]),
      ),
      const SizedBox(height: 14),
      SectionCard(
        title: tr('Jobs'),
        icon: Icons.work_outline,
        subtitle: tr('${a.jobsActive} active · ${a.jobsInactive} inactive'),
        child: SeriesChart(series: [('Jobs posted', _indigo, a.jobsPosted)]),
      ),
      const SizedBox(height: 14),
      SectionCard(
        title: tr('Businesses'),
        icon: Icons.storefront_outlined,
        subtitle: tr('${a.businessTotal} total · ${a.businessActive} active · ${a.businessVerified} verified'),
        child: SeriesChart(series: [('Registered', _teal, a.businessRegistered)]),
      ),
      const SizedBox(height: 14),
      SectionCard(
        title: tr('Members by country'),
        icon: Icons.public,
        child: a.countries.isEmpty
            ? EmptyHint(message: tr('No data for this period.'))
            : Column(children: [
                for (final c in a.countries.take(10))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(children: [
                      SizedBox(width: 110, child: Text(c.country, overflow: TextOverflow.ellipsis)),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: c.count / maxCountry,
                            minHeight: 10,
                            backgroundColor: theme.colorScheme.surfaceContainerHighest,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(width: 44, child: Text('${c.count}', textAlign: TextAlign.end)),
                    ]),
                  ),
              ]),
      ),
    ]);
  }
}

/// Line chart for one or more [Series] sharing the same buckets.
class SeriesChart extends StatelessWidget {
  const SeriesChart({super.key, required this.series});

  final List<(String name, Color color, Series data)> series;

  static String _label(String raw) {
    final d = DateTime.tryParse(raw.length == 7 ? '$raw-01' : raw);
    if (d == null) return raw;
    return raw.length == 7 ? DateFormat('MMM yy').format(d) : DateFormat('MMM d').format(d);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labels = series.first.$3.labels;
    final n = labels.length;
    if (n == 0) return EmptyHint(message: tr('No data for this period.'));
    final maxY = series.expand((s) => s.$3.data).fold<int>(0, math.max);
    final labelStep = math.max(1, (n / 5).ceil());
    final muted = theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (series.length > 1) ...[
        Wrap(spacing: 14, runSpacing: 6, children: [
          for (final (name, color, data) in series)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text('${tr(name)} ${AnalyticsOverview.sum(data)}', style: theme.textTheme.labelMedium),
            ]),
        ]),
        const SizedBox(height: 12),
      ],
      SizedBox(
        height: 200,
        child: LineChart(
          LineChartData(
            minX: 0,
            maxX: math.max(1, n - 1).toDouble(),
            minY: 0,
            maxY: math.max(4, maxY * 1.15).toDouble(),
            gridData: FlGridData(
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) => FlLine(color: theme.colorScheme.outlineVariant, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 32,
                  getTitlesWidget: (value, meta) => value == meta.max
                      ? const SizedBox.shrink()
                      : SideTitleWidget(meta: meta, child: Text(meta.formattedValue, style: muted)),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  interval: 1,
                  getTitlesWidget: (value, meta) {
                    final i = value.round();
                    if (i < 0 || i >= n || i % labelStep != 0) return const SizedBox.shrink();
                    return SideTitleWidget(meta: meta, child: Text(_label(labels[i]), style: muted));
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => theme.colorScheme.inverseSurface,
                getTooltipItems: (spots) => [
                  for (final s in spots)
                    LineTooltipItem(
                      '${s.barIndex == 0 ? '${_label(labels[s.x.round()])}\n' : ''}'
                      '${tr(series[s.barIndex].$1)}: ${s.y.round()}',
                      TextStyle(color: theme.colorScheme.onInverseSurface, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                ],
              ),
            ),
            lineBarsData: [
              for (final (_, color, data) in series)
                LineChartBarData(
                  spots: [for (var x = 0; x < data.data.length; x++) FlSpot(x.toDouble(), data.data[x].toDouble())],
                  isCurved: true,
                  preventCurveOverShooting: true,
                  color: color,
                  barWidth: 2.5,
                  dotData: FlDotData(show: n <= 31),
                ),
            ],
          ),
        ),
      ),
    ]);
  }
}

// ── Audit log ───────────────────────────────────────────────────────────────

/// Every admin action, filterable by action, resource, admin and date.
class AuditLogScreen extends ConsumerWidget {
  const AuditLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    // The full audit trail is Super Admin only (the server refuses Admins too).
    if (!(ref.watch(currentUserProvider)?.isSuperAdmin ?? false)) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Audit log'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(tr('Only a Super Admin can view the full audit log.'), textAlign: TextAlign.center),
          ),
        ),
      );
    }
    final filters = ref.watch(auditFiltersProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Audit log')),
        actions: [
          IconButton(
            tooltip: tr('Filters'),
            icon: Badge(
              isLabelVisible: filters.isNotEmpty,
              label: Text('${filters.length}'),
              child: const Icon(Icons.tune),
            ),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (_) => const AuditFilterSheet(),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: PagedListView<AuditLogEntry>(
          provider: auditLogProvider,
          separator: 0,
          emptyIcon: Icons.history,
          emptyMessage: tr(filters.isEmpty ? 'No admin actions recorded yet.' : 'No actions match these filters.'),
          itemBuilder: (context, log) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: AppAvatar(name: log.actor?.name ?? 'System', imagePath: log.actor?.avatar, size: 36),
            title: Text.rich(
              TextSpan(children: [
                TextSpan(text: log.actor?.name ?? 'System', style: const TextStyle(fontWeight: FontWeight.w600)),
                const TextSpan(text: '  '),
                TextSpan(
                  text: AuditFormat.titleCaseCode(log.action),
                  style: TextStyle(color: AuditFormat.actionColor(log.action)),
                ),
              ]),
            ),
            subtitle: Text(
              [
                if (AuditFormat.target(log).isNotEmpty) AuditFormat.target(log),
                log.createdAt == null ? '—' : timeAgo(log.createdAt!),
              ].join(' · '),
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      ),
    );
  }
}

class AuditFilterSheet extends ConsumerWidget {
  const AuditFilterSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(auditFiltersProvider);
    final q = ref.read(auditFiltersProvider.notifier);
    final facets = ref.watch(auditFacetsProvider);
    final day = DateFormat('yyyy-MM-dd');
    Widget section(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(title), style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            child,
          ]),
        );
    Widget dropdown(String key, List<(String, String)> options) => DropdownButtonFormField<String>(
          initialValue: options.any((o) => o.$1 == f[key]) ? f[key] : null,
          isExpanded: true,
          decoration: const InputDecoration(isDense: true),
          hint: Text(tr('Any')),
          items: [
            DropdownMenuItem(child: Text(tr('Any'))),
            for (final (v, l) in options) DropdownMenuItem(value: v, child: Text(l, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => q.set(key, v),
        );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(tr('Filters'), style: Theme.of(context).textTheme.titleLarge)),
            TextButton(onPressed: q.clear, child: Text(tr('Clear filters'))),
          ]),
          ...facets.when(
            data: (x) => [
              section('Action', dropdown('action', [for (final a in x.actions) (a, AuditFormat.titleCaseCode(a))])),
              section('Resource', dropdown('resource', [for (final r in x.resources) (r, AuditFormat.titleCaseCode(r))])),
              section('Admin', dropdown('actorId', [for (final a in x.actors) (a.id, a.name)])),
            ],
            loading: () => [const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator())],
            error: (_, _) => [InlineError(message: tr('Could not load filter options.'), onRetry: () => ref.invalidate(auditFacetsProvider))],
          ),
          section(
            'Date',
            OutlinedButton.icon(
              icon: const Icon(Icons.date_range),
              label: Text(f['dateFrom'] == null ? tr('Any date') : '${f['dateFrom']} → ${f['dateTo']}'),
              onPressed: () async {
                final now = DateTime.now();
                final picked = await showDateRangePicker(context: context, firstDate: DateTime(now.year - 5), lastDate: now);
                if (picked == null) return;
                q
                  ..set('dateFrom', day.format(picked.start))
                  ..set('dateTo', day.format(picked.end));
              },
            ),
          ),
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Show results'))),
        ]),
      ),
    );
  }
}
