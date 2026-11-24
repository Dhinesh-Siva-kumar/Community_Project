import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/paged_list.dart';
import '../../listings/domain/listing.dart';
import '../../reels/presentation/admin/admin_reels_screen.dart';
import '../data/admin_reports_repository.dart';

// ── State ───────────────────────────────────────────────────────────────────

class AdminReportQueryController extends Notifier<AdminReportQuery> {
  @override
  AdminReportQuery build() => const AdminReportQuery();

  void setStatus(String? s) => state = state.copyWith(status: s, clearStatus: s == null);
  void setType(String? t) => state = state.copyWith(targetType: t, clearType: t == null);
  void setSearch(String s) => state = state.copyWith(search: s);
}

final adminReportQueryProvider =
    NotifierProvider<AdminReportQueryController, AdminReportQuery>(AdminReportQueryController.new);

class AdminReportsController extends PagedController<AdminReport> {
  late AdminReportQuery _q;

  @override
  Future<Paged<AdminReport>> build() {
    _q = ref.watch(adminReportQueryProvider);
    return fetchPage(1);
  }

  @override
  Future<Paged<AdminReport>> fetchPage(int page) => ref.read(adminReportsRepositoryProvider).list(_q, page: page);
}

final adminReportsProvider =
    AsyncNotifierProvider.autoDispose<AdminReportsController, Paged<AdminReport>>(AdminReportsController.new);

/// Open reports (More-menu badge).
final adminPendingReportsProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(adminReportsRepositoryProvider).pendingCount(),
);

// ── Labels ──────────────────────────────────────────────────────────────────

String reportTypeLabel(String type) => tr(switch (type) {
      'USER' => 'Member',
      'POST' => 'Post',
      'BUSINESS' => 'Business',
      'JOB' => 'Job',
      'COMMUNITY' => 'Community',
      'EVENT' => 'Event',
      'REEL' => 'Reel',
      'REEL_COMMENT' => 'Reel comment',
      'CHAT_MESSAGE' => 'Chat message',
      _ => type,
    });

IconData reportTypeIcon(String type) => switch (type) {
      'USER' => Icons.person_outline,
      'POST' => Icons.article_outlined,
      'BUSINESS' => Icons.storefront_outlined,
      'JOB' => Icons.work_outline,
      'COMMUNITY' => Icons.groups_outlined,
      'EVENT' => Icons.event_outlined,
      'REEL' => Icons.slow_motion_video,
      'REEL_COMMENT' => Icons.mode_comment_outlined,
      'CHAT_MESSAGE' => Icons.chat_bubble_outline,
      _ => Icons.flag_outlined,
    };

String reportReasonLabel(String reason) => tr(switch (reason) {
      'SPAM' => 'Spam',
      'FAKE_SCAM' => 'Fake or scam',
      'INAPPROPRIATE_CONTENT' => 'Inappropriate content',
      'HARASSMENT' => 'Harassment',
      'COPYRIGHT' => 'Copyright',
      _ => 'Other',
    });

String reportStatusLabel(String status) => tr(switch (status) {
      'PENDING' => 'Open',
      'REVIEWED' => 'Reviewed',
      _ => 'Dismissed',
    });

// ── Screen ──────────────────────────────────────────────────────────────────

/// Reports from members (posts, accounts, listings, reels…): review the
/// reported item, then mark it reviewed or dismiss it — the web `/admin/reports`.
class AdminReportsScreen extends ConsumerStatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  ConsumerState<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends ConsumerState<AdminReportsScreen> {
  late final _search = TextEditingController(text: ref.read(adminReportQueryProvider).search);
  Timer? _debounce;

  static const _statuses = <(String?, String)>[('PENDING', 'Open'), ('REVIEWED', 'Reviewed'), ('DISMISSED', 'Dismissed'), (null, 'All')];
  static const _types = <String?>[null, 'USER', 'POST', 'REEL', 'REEL_COMMENT', 'CHAT_MESSAGE', 'COMMUNITY', 'BUSINESS', 'JOB', 'EVENT'];

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = ref.watch(adminReportQueryProvider);
    final notifier = ref.read(adminReportQueryProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Reports'))),
      body: SafeArea(
        child: PagedListView<AdminReport>(
          provider: adminReportsProvider,
          separator: 8,
          emptyIcon: Icons.verified_user_outlined,
          emptyMessage: q.status == 'PENDING' ? tr('No open reports. All clear!') : tr('No reports match.'),
          header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _search,
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 350), () => notifier.setSearch(v));
              },
              decoration: InputDecoration(hintText: tr('Search by reporter'), prefixIcon: const Icon(Icons.search), isDense: true),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final (value, label) in _statuses)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(label: Text(tr(label)), selected: q.status == value, onSelected: (_) => notifier.setStatus(value)),
                  ),
              ]),
            ),
            const SizedBox(height: 4),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final t in _types)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      avatar: t == null ? null : Icon(reportTypeIcon(t), size: 16),
                      label: Text(t == null ? tr('All types') : reportTypeLabel(t)),
                      selected: q.targetType == t,
                      showCheckmark: false,
                      onSelected: (_) => notifier.setType(t),
                    ),
                  ),
              ]),
            ),
          ]),
          itemBuilder: (context, r) => _ReportCard(report: r),
        ),
      ),
    );
  }
}

class _ReportCard extends ConsumerWidget {
  const _ReportCard({required this.report});

  final AdminReport report;

  /// Where the reported item opens for an admin, or null when it has no page.
  String? _targetRoute() => switch (report.targetType) {
        'USER' => AppRoutes.adminUserDetail(report.targetId),
        'COMMUNITY' => AppRoutes.adminCommunityDetail(report.targetId),
        'BUSINESS' => AppRoutes.listingDetail(ListingKind.business, report.targetId, admin: true),
        'JOB' => AppRoutes.listingDetail(ListingKind.jobs, report.targetId, admin: true),
        'EVENT' => AppRoutes.listingDetail(ListingKind.events, report.targetId, admin: true),
        'REEL' => AppRoutes.adminReels,
        _ => null,
      };

  void _open(BuildContext context, WidgetRef ref) {
    final route = _targetRoute();
    if (route == null) return;
    // Reels have no per-id admin page: open the moderation list on Reported.
    if (report.targetType == 'REEL') ref.read(adminReelQueryProvider.notifier).setStatus('REPORTED');
    unawaited(context.push(route));
  }

  Future<void> _resolve(BuildContext context, WidgetRef ref, {required bool reviewed}) async {
    final result = await showDialog<({String note, bool block})>(
      context: context,
      builder: (_) => _ResolveDialog(reviewed: reviewed, canBlock: reviewed && report.targetType == 'USER'),
    );
    if (result == null || !context.mounted) return;
    try {
      await ref.read(adminReportsRepositoryProvider).resolve(report.id, reviewed: reviewed, note: result.note, blockUser: result.block);
      if (context.mounted) context.showSnack(tr(reviewed ? 'Marked as reviewed' : 'Report dismissed'));
      ref
        ..invalidate(adminReportsProvider)
        ..invalidate(adminPendingReportsProvider);
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = report;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final route = _targetRoute();
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(radius: 16, child: Icon(reportTypeIcon(r.targetType), size: 18)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(reportTypeLabel(r.targetType), style: theme.textTheme.labelMedium?.copyWith(color: muted)),
                InkWell(
                  onTap: route == null ? null : () => _open(context, ref),
                  child: Text(
                    r.targetLabel ?? tr('(no longer available)'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: route == null ? null : theme.colorScheme.primary,
                      decoration: route == null ? null : TextDecoration.underline,
                    ),
                  ),
                ),
              ]),
            ),
            _StatusTag(status: r.status),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 4, children: [
            Chip(
              visualDensity: VisualDensity.compact,
              avatar: Icon(Icons.flag_outlined, size: 16, color: theme.colorScheme.error),
              label: Text(reportReasonLabel(r.reason)),
            ),
          ]),
          if (r.details != null) ...[
            const SizedBox(height: 6),
            Text('“${r.details}”', style: const TextStyle(fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: 6),
          Text(
            [
              tr('Reported by {name}').replaceAll('{name}', r.reporterName ?? tr('a member')),
              if (r.createdAt != null) timeAgo(r.createdAt!),
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          if (!r.isPending && (r.resolvedByName != null || r.adminNote != null)) ...[
            const SizedBox(height: 6),
            Text(
              [
                if (r.resolvedByName != null) tr('{status} by {name}').replaceAll('{status}', reportStatusLabel(r.status)).replaceAll('{name}', r.resolvedByName!),
                ?r.adminNote,
              ].join(' — '),
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (r.isPending) ...[
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => _resolve(context, ref, reviewed: false), child: Text(tr('Dismiss'))),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => _resolve(context, ref, reviewed: true),
                icon: const Icon(Icons.check, size: 18),
                label: Text(tr('Mark reviewed')),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      'PENDING' => (const Color(0xFFFEF3C7), const Color(0xFF92400E)),
      'REVIEWED' => (const Color(0xFFDCFCE7), const Color(0xFF166534)),
      _ => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
    };
    return DecoratedBox(
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(reportStatusLabel(status), style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _ResolveDialog extends StatefulWidget {
  const _ResolveDialog({required this.reviewed, required this.canBlock});

  final bool reviewed, canBlock;

  @override
  State<_ResolveDialog> createState() => _ResolveDialogState();
}

class _ResolveDialogState extends State<_ResolveDialog> {
  final _note = TextEditingController();
  bool _block = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr(widget.reviewed ? 'Mark as reviewed?' : 'Dismiss this report?')),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr(widget.reviewed
              ? 'Use this when you have dealt with the reported item.'
              : 'Use this when nothing needs to be done.')),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            maxLength: 1000,
            minLines: 1,
            maxLines: 4,
            decoration: InputDecoration(labelText: tr('Note for other admins (optional)')),
          ),
          if (widget.canBlock)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _block,
              onChanged: (v) => setState(() => _block = v ?? false),
              title: Text(tr('Also block this member')),
            ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Cancel'))),
          FilledButton(
            onPressed: () => Navigator.of(context).pop((note: _note.text, block: _block)),
            child: Text(tr(widget.reviewed ? 'Mark reviewed' : 'Dismiss')),
          ),
        ],
      );
}
