import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/json_utils.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/async_section.dart';
import '../../../../core/widgets/network_image_box.dart';
import '../../../../core/widgets/paged_list.dart';
import '../../../../core/widgets/reason_dialog.dart';
import '../../data/admin_reels_repository.dart';
import '../../domain/reel.dart';
import '../widgets/reel_page.dart' show compactCount;
import 'admin_reel_categories.dart';
import 'admin_reel_music.dart';
import 'admin_reel_preview.dart';
import 'reel_reports_sheet.dart';

// ── State ───────────────────────────────────────────────────────────────────

class AdminReelQueryController extends Notifier<AdminReelQuery> {
  @override
  AdminReelQuery build() => const AdminReelQuery();

  void setStatus(String? status) => state = state.copyWith(status: status, clearStatus: status == null);
  void setSearch(String search) => state = state.copyWith(search: search);
}

final adminReelQueryProvider = NotifierProvider<AdminReelQueryController, AdminReelQuery>(AdminReelQueryController.new);

class AdminReelsController extends PagedController<AdminReel> {
  late AdminReelQuery _q;

  @override
  Future<Paged<AdminReel>> build() {
    _q = ref.watch(adminReelQueryProvider);
    return fetchPage(1);
  }

  @override
  Future<Paged<AdminReel>> fetchPage(int page) => ref.read(adminReelsRepositoryProvider).list(_q, page: page);

  /// Applies a moderation result: replaces the reel, or drops it when it no
  /// longer belongs in the current filter (e.g. approved from Pending).
  void applied(Reel updated) {
    final status = _q.status;
    final stillFits = status == null ||
        status == 'REPORTED' ||
        (status == 'FEATURED' ? updated.isFeatured : updated.status.name.toUpperCase() == status);
    updateItems((items) => stillFits
        ? [for (final i in items) i.reel.id == updated.id ? i.withReel(updated) : i]
        : items.where((i) => i.reel.id != updated.id).toList());
  }

  void removed(String id) => updateItems((items) => items.where((i) => i.reel.id != id).toList());
}

final adminReelsProvider =
    AsyncNotifierProvider.autoDispose<AdminReelsController, Paged<AdminReel>>(AdminReelsController.new);

final adminReelStatsProvider = FutureProvider.autoDispose<AdminReelStats>(
  (ref) => ref.watch(adminReelsRepositoryProvider).stats(),
);

/// Reels waiting for review (More-menu badge).
final adminPendingReelsProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(adminReelsRepositoryProvider).pendingCount(),
);

// ── Actions ─────────────────────────────────────────────────────────────────

/// The moderation actions that make sense for [r]'s current state.
List<String> reelActionsFor(Reel r) => [
      if (r.status == ReelStatus.pending) ...['approve', 'reject'],
      if (r.status == ReelStatus.rejected) 'approve',
      if (r.status == ReelStatus.approved) 'hide',
      if (r.status == ReelStatus.hidden) 'unhide',
      if (r.status == ReelStatus.approved && r.isPublic) r.isFeatured ? 'unfeature' : 'feature',
      'remove',
    ];

String reelActionLabel(String action) => tr(switch (action) {
      'approve' => 'Approve',
      'reject' => 'Reject',
      'hide' => 'Hide',
      'unhide' => 'Unhide',
      'feature' => 'Feature',
      'unfeature' => 'Unfeature',
      _ => 'Remove',
    });

IconData reelActionIcon(String action) => switch (action) {
      'approve' => Icons.check_circle_outline,
      'reject' => Icons.block,
      'hide' => Icons.visibility_off_outlined,
      'unhide' => Icons.visibility_outlined,
      'feature' => Icons.star_outline,
      'unfeature' => Icons.star,
      _ => Icons.delete_outline,
    };

/// Runs [action] on [r] (asking for a reason / confirmation first where the
/// web does). Returns the updated reel, [r] unchanged for `remove`, or null
/// when cancelled or failed. [onWorking] runs once the request starts (after
/// any dialog), so callers can show progress only while it is in flight.
Future<({Reel reel, bool removed})?> runReelAction(
  BuildContext context,
  WidgetRef ref,
  Reel r,
  String action, {
  VoidCallback? onWorking,
}) async {
  final repo = ref.read(adminReelsRepositoryProvider);
  String? reason;
  switch (action) {
    case 'reject' || 'hide' || 'remove':
      // Hide and an admin Remove must explain themselves to the creator
      // (min 3 chars, matching the server); Reject stays optional.
      final reasonRequired = action == 'hide' || action == 'remove';
      reason = await showReasonDialog(
        context,
        title: tr(switch (action) {
          'reject' => 'Reject this reel?',
          'hide' => 'Hide this reel?',
          _ => 'Remove this reel?',
        }),
        message: tr(switch (action) {
          'reject' => 'The creator is told it was not approved, with your reason.',
          'hide' => 'It disappears from feeds until you unhide it. The creator is notified.',
          _ => 'It is deleted for everyone. This cannot be undone from the app.',
        }),
        confirmLabel: reelActionLabel(action),
        mustProvide: reasonRequired,
        minLength: 3,
        destructive: action != 'hide',
      );
      if (reason == null) return null;
  }
  onWorking?.call();
  try {
    final trimmed = reason?.trim();
    final why = trimmed == null || trimmed.isEmpty ? null : trimmed;
    final Reel updated;
    switch (action) {
      case 'approve':
        updated = await repo.approve(r.id);
      case 'reject':
        updated = await repo.reject(r.id, reason: why);
      case 'hide':
        updated = await repo.hide(r.id, reason: why);
      case 'unhide':
        updated = await repo.unhide(r.id);
      case 'feature' || 'unfeature':
        updated = await repo.setFeatured(r.id, action == 'feature');
      default:
        await repo.remove(r.id, reason: why);
        if (context.mounted) context.showSnack(tr('Reel removed'));
        ref
          ..invalidate(adminReelStatsProvider)
          ..invalidate(adminPendingReelsProvider);
        return (reel: r, removed: true);
    }
    if (context.mounted) {
      context.showSnack(tr(switch (action) {
        'approve' => 'Reel approved',
        'reject' => 'Reel rejected',
        'hide' => 'Reel hidden',
        'unhide' => 'Reel visible again',
        'feature' => 'Reel featured',
        _ => 'Reel no longer featured',
      }));
    }
    ref
      ..invalidate(adminReelStatsProvider)
      ..invalidate(adminPendingReelsProvider);
    return (reel: updated, removed: false);
  } on ApiException catch (e) {
    if (context.mounted) context.showSnack(e.message, error: true);
    return null;
  }
}

// ── Screen ──────────────────────────────────────────────────────────────────

/// Admin Reels: review queue and all reels, the music library and
/// categories — the web `/admin/reels` page with its three views.
class AdminReelsScreen extends StatelessWidget {
  const AdminReelsScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        initialIndex: initialTab.clamp(0, 2),
        child: Scaffold(
          appBar: AppBar(
            title: Text(tr('Reels')),
            // Lets an admin browse/upload exactly like a member, reusing the
            // same screens under /admin/reels/watch (see app_router.dart).
            actions: [
              IconButton(
                tooltip: tr('Watch feed'),
                icon: const Icon(Icons.play_circle_outline),
                onPressed: () => context.push(AppRoutes.adminReelsWatch),
              ),
              IconButton(
                tooltip: tr('Create a reel'),
                icon: const Icon(Icons.add_box_outlined),
                onPressed: () => context.push(AppRoutes.adminReelCreate),
              ),
            ],
            bottom: TabBar(tabs: [
              Tab(icon: const Icon(Icons.slow_motion_video), text: tr('Reels')),
              Tab(icon: const Icon(Icons.library_music_outlined), text: tr('Music')),
              Tab(icon: const Icon(Icons.category_outlined), text: tr('Categories')),
            ]),
          ),
          body: const SafeArea(
            child: TabBarView(children: [_ReviewTab(), AdminReelMusicTab(), AdminReelCategoriesTab()]),
          ),
        ),
      );
}

class _ReviewTab extends ConsumerStatefulWidget {
  const _ReviewTab();

  @override
  ConsumerState<_ReviewTab> createState() => _ReviewTabState();
}

class _ReviewTabState extends ConsumerState<_ReviewTab> {
  late final _search = TextEditingController(text: ref.read(adminReelQueryProvider).search);
  Timer? _debounce;
  bool _defaultTabApplied = false;

  static const _filters = <(String?, String)>[
    ('PENDING', 'Pending'),
    ('APPROVED', 'Published'),
    ('REPORTED', 'Reported'),
    ('FEATURED', 'Featured'),
    ('HIDDEN', 'Hidden'),
    ('REJECTED', 'Rejected'),
    ('FAILED', 'Failed'),
    (null, 'All'),
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(AdminReel item) async {
    final result = await Navigator.of(context).push<({Reel reel, bool removed})>(
      MaterialPageRoute(builder: (_) => AdminReelPreviewScreen(item: item)),
    );
    _applyResult(result);
  }

  Future<void> _openReports(AdminReel item) async {
    final result = await showReelReportsSheet(context, item);
    _applyResult(result);
  }

  void _applyResult(({Reel reel, bool removed})? result) {
    if (result == null || !mounted) return;
    final c = ref.read(adminReelsProvider.notifier);
    result.removed ? c.removed(result.reel.id) : c.applied(result.reel);
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(adminReelQueryProvider);
    final statsAsync = ref.watch(adminReelStatsProvider);
    final stats = statsAsync.value;
    final theme = Theme.of(context);

    // No explicit tab chosen yet: default to Pending while there's a queue,
    // otherwise land on All rather than an empty Pending tab (web parity).
    if (!_defaultTabApplied && stats != null) {
      _defaultTabApplied = true;
      if (query.status == 'PENDING' && stats.count('PENDING') == 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) ref.read(adminReelQueryProvider.notifier).setStatus(null);
        });
      }
    }

    return PagedListView<AdminReel>(
      provider: adminReelsProvider,
      separator: 8,
      emptyIcon: Icons.slow_motion_video,
      emptyMessage: query.status == 'PENDING' ? tr('No reels waiting for review.') : tr('No reels match.'),
      header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (stats != null) _StatsStrip(stats: stats),
        if (stats != null && !stats.ffmpegAvailable)
          Card(
            color: theme.colorScheme.errorContainer,
            child: ListTile(
              leading: Icon(Icons.warning_amber_rounded, color: theme.colorScheme.onErrorContainer),
              title: Text(
                tr('Video processing is unavailable on the server (ffmpeg missing). Uploads are paused.'),
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          ),
        const SizedBox(height: 8),
        TextField(
          controller: _search,
          onChanged: (v) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 350), () => ref.read(adminReelQueryProvider.notifier).setSearch(v));
          },
          decoration: InputDecoration(
            hintText: tr('Search caption or creator'),
            prefixIcon: const Icon(Icons.search),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (value, label) in _filters)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(_chipLabel(label, value, stats)),
                  selected: query.status == value,
                  onSelected: (_) => ref.read(adminReelQueryProvider.notifier).setStatus(value),
                ),
              ),
          ]),
        ),
      ]),
      itemBuilder: (context, item) => _AdminReelTile(item: item, onTap: () => _open(item), onReports: () => _openReports(item)),
    );
  }

  static String _chipLabel(String label, String? value, AdminReelStats? stats) {
    final n = switch (value) {
      'REPORTED' => stats?.pendingReports,
      'PENDING' || 'HIDDEN' || 'REJECTED' || 'FAILED' => stats?.count(value!),
      null => stats?.total,
      _ => null,
    };
    return n == null || n == 0 ? tr(label) : '${tr(label)} ($n)';
  }
}

class _StatsStrip extends StatelessWidget {
  const _StatsStrip({required this.stats});

  final AdminReelStats stats;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.hourglass_top_rounded, stats.count('PENDING'), 'Pending'),
      (Icons.check_circle_outline, stats.count('APPROVED'), 'Published'),
      (Icons.flag_outlined, stats.pendingReports, 'Open reports'),
      (Icons.upload_outlined, stats.uploadsLast7Days, 'Uploads (7 days)'),
      (Icons.visibility_outlined, stats.views, 'Views'),
    ];
    final theme = Theme.of(context);
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final (icon, n, label) = items[i];
          return Container(
            width: 112,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 18, color: AppColors.primaryDarker),
              const Spacer(),
              Text(compactCount(n), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall),
            ]),
          );
        },
      ),
    );
  }
}

/// Status pill colours for a reel.
(Color, Color) reelStatusColors(ReelStatus s, ColorScheme scheme) => switch (s) {
      ReelStatus.pending => (const Color(0xFFFEF3C7), const Color(0xFF92400E)),
      ReelStatus.approved => (const Color(0xFFDCFCE7), const Color(0xFF166534)),
      ReelStatus.rejected || ReelStatus.failed => (scheme.errorContainer, scheme.onErrorContainer),
      ReelStatus.hidden => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
      _ => (scheme.secondaryContainer, scheme.onSecondaryContainer),
    };

class ReelStatusPill extends StatelessWidget {
  const ReelStatusPill({super.key, required this.reel});

  final Reel reel;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = reelStatusColors(reel.status, Theme.of(context).colorScheme);
    return DecoratedBox(
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(reel.status.label, style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _AdminReelTile extends StatelessWidget {
  const _AdminReelTile({required this.item, required this.onTap, required this.onReports});

  final AdminReel item;
  final VoidCallback onTap, onReports;

  @override
  Widget build(BuildContext context) {
    final r = item.reel;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final when = r.publishedAt ?? r.createdAt;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 72,
                height: 112,
                child: Stack(fit: StackFit.expand, children: [
                  const ColoredBox(color: AppColors.stone900),
                  if (r.coverUrl != null) NetworkImageBox(path: r.coverUrl, fallbackIcon: Icons.movie_outlined),
                  if (r.durationMs != null)
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(5)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          child: Text(
                            formatReelDuration(r.durationMs!),
                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  ReelStatusPill(reel: r),
                  if (!r.isPublic) _MiniTag(icon: Icons.lock_outline, label: tr('Only me')),
                  if (r.isFeatured) _MiniTag(icon: Icons.star, label: tr('Featured')),
                  if (item.pendingReports > 0)
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: onReports,
                      child: _MiniTag(
                        icon: Icons.flag,
                        label: item.pendingReports == 1
                            ? tr('1 report')
                            : tr('{n} reports').replaceAll('{n}', '${item.pendingReports}'),
                        color: theme.colorScheme.error,
                      ),
                    ),
                ]),
                const SizedBox(height: 6),
                Text(
                  r.caption.trim().isEmpty ? tr('No caption') : r.caption.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontStyle: r.caption.trim().isEmpty ? FontStyle.italic : null,
                  ),
                ),
                const SizedBox(height: 6),
                Row(children: [
                  AppAvatar(name: r.user.name, imagePath: r.user.avatar, size: 20),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      [r.user.name, if (when != null) timeAgo(when)].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ),
                ]),
                const SizedBox(height: 4),
                Text(
                  '${compactCount(r.views)} ${tr('views')} · ${compactCount(r.likes)} ${tr('likes')}'
                  ' · ${compactCount(r.comments)} ${tr('comments')} · ${compactCount(r.shares)} ${tr('shares')}'
                  '${r.category == null ? '' : ' · ${r.category!.name}'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                if (r.rejectionReason != null && r.rejectionReason!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${tr('Reason')}: ${r.rejectionReason!.trim()}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                  ),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 13, color: c),
      const SizedBox(width: 3),
      Text(label, style: TextStyle(fontSize: 11.5, color: c, fontWeight: FontWeight.w600)),
    ]);
  }
}

/// 0:46 style length.
String formatReelDuration(int ms) {
  final s = (ms / 1000).round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// "12 Mar 2026" for admin lists.
String adminDate(DateTime d) => DateFormat('d MMM yyyy').format(d.toLocal());

/// Loading / error wrapper used by the Music and Categories tabs.
Widget adminAsync<T>(AsyncValue<T> value, VoidCallback onRetry, Widget Function(T) data) =>
    AsyncSection<T>(value: value, onRetry: onRetry, data: data);
