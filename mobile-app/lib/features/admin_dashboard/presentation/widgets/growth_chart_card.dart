import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/async_section.dart';
import '../../../../core/widgets/section_card.dart';
import '../../domain/entities/admin_entities.dart';
import '../controllers/admin_dashboard_providers.dart';

/// "Growth Trends": new users, communities and posts per day.
class GrowthChartCard extends ConsumerWidget {
  const GrowthChartCard({super.key});

  static const series = [
    ('Users', AppColors.primaryDarker),
    ('Communities', Color(0xFF4F46E5)),
    ('Posts', Color(0xFF0D9488)),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(chartRangeProvider);
    final chart = ref.watch(growthChartProvider);

    return SectionCard(
      title: tr('Growth Trends'),
      icon: Icons.show_chart,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<ChartRange>(
            showSelectedIcon: false,
            segments: [
              for (final r in ChartRange.values) ButtonSegment(value: r, label: Text(tr(r.label))),
            ],
            selected: {range},
            onSelectionChanged: (s) => ref.read(chartRangeProvider.notifier).select(s.first),
          ),
          const SizedBox(height: 12),
          AsyncSection(
            value: chart,
            skeletonHeight: 260,
            onRetry: () => ref.invalidate(growthChartProvider),
            data: (data) => _ChartBody(data: data),
          ),
        ],
      ),
    );
  }
}

class _ChartBody extends StatelessWidget {
  const _ChartBody({required this.data});

  final GrowthChart data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final values = [data.users, data.communities, data.posts];
    final n = data.labels.length;
    if (n == 0) return EmptyHint(message: tr('No data for this period.'));

    final maxY = values.expand((v) => v).fold<int>(0, math.max);
    final labelStep = math.max(1, (n / 6).ceil());
    final muted = theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final (i, (name, color)) in GrowthChartCard.series.indexed)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text(tr('$name ${values[i].fold<int>(0, (a, b) => a + b)}'),
                      style: theme.textTheme.labelMedium),
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 220,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: (n - 1).toDouble(),
              minY: 0,
              maxY: math.max(4, maxY * 1.15).toDouble(),
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: theme.colorScheme.outlineVariant, strokeWidth: 1),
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
                      return SideTitleWidget(
                        meta: meta,
                        child: Text(DateFormat('MMM d').format(data.labels[i]), style: muted),
                      );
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
                        '${s.barIndex == 0 ? '${DateFormat('MMM d').format(data.labels[s.x.round()])}\n' : ''}'
                        '${GrowthChartCard.series[s.barIndex].$1}: ${s.y.round()}',
                        TextStyle(
                          color: theme.colorScheme.onInverseSurface,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              lineBarsData: [
                for (final (i, (_, color)) in GrowthChartCard.series.indexed)
                  LineChartBarData(
                    spots: [
                      for (var x = 0; x < n && x < values[i].length; x++)
                        FlSpot(x.toDouble(), values[i][x].toDouble()),
                    ],
                    isCurved: true,
                    preventCurveOverShooting: true,
                    color: color,
                    barWidth: 2.5,
                    dotData: FlDotData(show: n <= 30),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
