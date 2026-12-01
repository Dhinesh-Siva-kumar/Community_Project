import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/utils/extensions.dart';
import '../../../admin_tools/data/admin_reports_repository.dart';
import '../../../admin_tools/presentation/admin_reports_screen.dart' show adminPendingReportsProvider, reportReasonLabel, reportStatusLabel;
import '../../data/admin_reels_repository.dart';
import '../../domain/reel.dart';
import 'admin_reels_screen.dart';

/// Opens the reports for [item]'s reel, with Hide/Remove for the reel itself
/// and Mark reviewed / Dismiss per report — the web's reel-reports-panel drawer.
Future<({Reel reel, bool removed})?> showReelReportsSheet(BuildContext context, AdminReel item) {
  return showModalBottomSheet<({Reel reel, bool removed})>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ReelReportsSheet(item: item),
  );
}

class _ReelReportsSheet extends ConsumerStatefulWidget {
  const _ReelReportsSheet({required this.item});

  final AdminReel item;

  @override
  ConsumerState<_ReelReportsSheet> createState() => _ReelReportsSheetState();
}

class _ReelReportsSheetState extends ConsumerState<_ReelReportsSheet> {
  late Reel _reel = widget.item.reel;
  List<AdminReport>? _reports;
  bool _loading = true;
  String? _workingReportId;
  bool _workingReel = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final page = await ref.read(adminReportsRepositoryProvider).list(
            AdminReportQuery(status: null, targetType: 'REEL', targetId: _reel.id),
          );
      if (mounted) setState(() { _reports = page.items; _loading = false; });
    } on ApiException {
      if (mounted) setState(() { _reports = const []; _loading = false; });
    }
  }

  int get _pendingCount => (_reports ?? const []).where((r) => r.isPending).length;

  Future<void> _resolve(AdminReport report, {required bool reviewed}) async {
    setState(() => _workingReportId = report.id);
    try {
      await ref.read(adminReportsRepositoryProvider).resolve(report.id, reviewed: reviewed);
      if (mounted) context.showSnack(tr(reviewed ? 'Marked as reviewed' : 'Report dismissed'));
      ref.invalidate(adminPendingReportsProvider);
      await _load();
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _workingReportId = null);
    }
  }

  Future<void> _reelAction(String action) async {
    setState(() => _workingReel = true);
    final result = await runReelAction(context, ref, _reel, action);
    if (!mounted) return;
    setState(() => _workingReel = false);
    if (result == null) return;
    if (result.removed) {
      Navigator.of(context).pop(result);
      return;
    }
    setState(() => _reel = result.reel);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(children: [
            Icon(Icons.flag, color: theme.colorScheme.error),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Reports'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text(
                  _pendingCount == 1 ? tr('1 open report') : tr('{n} open reports').replaceAll('{n}', '$_pendingCount'),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ]),
            ),
            IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            if (_reel.status == ReelStatus.approved)
              OutlinedButton.icon(
                onPressed: _workingReel ? null : () => _reelAction('hide'),
                icon: const Icon(Icons.visibility_off_outlined, size: 18),
                label: Text(tr('Hide')),
              ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _workingReel ? null : () => _reelAction('remove'),
              style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: Text(tr('Remove')),
            ),
          ]),
        ),
        const Divider(height: 16),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : (_reports?.isEmpty ?? true)
                  ? Center(child: Text(tr('No reports on this reel.'), style: TextStyle(color: muted)))
                  : ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      itemCount: _reports!.length,
                      separatorBuilder: (_, _) => const Divider(height: 20),
                      itemBuilder: (context, i) => _ReportRow(
                        report: _reports![i],
                        working: _workingReportId == _reports![i].id,
                        onReviewed: () => _resolve(_reports![i], reviewed: true),
                        onDismiss: () => _resolve(_reports![i], reviewed: false),
                      ),
                    ),
        ),
      ]),
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({required this.report, required this.working, required this.onReviewed, required this.onDismiss});

  final AdminReport report;
  final bool working;
  final VoidCallback onReviewed, onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final (bg, fg) = switch (report.status) {
      'PENDING' => (const Color(0xFFFEF3C7), const Color(0xFF92400E)),
      'REVIEWED' => (const Color(0xFFDCFCE7), const Color(0xFF166534)),
      _ => (theme.colorScheme.surfaceContainerHighest, theme.colorScheme.onSurfaceVariant),
    };
    final filed = report.createdAt;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        DecoratedBox(
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Text(reportStatusLabel(report.status), style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ),
        ),
        const Spacer(),
        if (filed != null)
          Text(
            '${DateFormat('d MMM yyyy, h:mm a').format(filed.toLocal())} (${filed.toLocal().timeZoneName})',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
      ]),
      const SizedBox(height: 6),
      Text(reportReasonLabel(report.reason), style: const TextStyle(fontWeight: FontWeight.w600)),
      if (report.details != null) ...[
        const SizedBox(height: 4),
        Text(report.details!, style: theme.textTheme.bodySmall),
      ],
      const SizedBox(height: 4),
      Text(
        tr('Filed by {name}').replaceAll('{name}', report.reporterName ?? tr('a member')),
        style: theme.textTheme.bodySmall?.copyWith(color: muted),
      ),
      if (!report.isPending) ...[
        const SizedBox(height: 4),
        Text(
          [
            tr('Resolved by {name}').replaceAll('{name}', report.resolvedByName ?? '—'),
            ?report.adminNote,
          ].join(' · '),
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
      ],
      if (report.isPending) ...[
        const SizedBox(height: 8),
        Row(children: [
          TextButton(onPressed: working ? null : onDismiss, child: Text(tr('Dismiss'))),
          const SizedBox(width: 8),
          FilledButton(onPressed: working ? null : onReviewed, child: Text(tr('Mark reviewed'))),
        ]),
      ],
    ]);
  }
}
