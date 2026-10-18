import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/page_accent.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/grid_card.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../domain/listing.dart';
import 'listing_cards.dart';

const _closingSoon = Color(0xFFEA580C);

/// "Job board" list card: logo, title and company, the salary as the
/// headline fact, type / mode / experience chips, and a footer with the
/// location, posted time and deadline. Expired jobs are dimmed.
class JobListCard extends StatelessWidget {
  const JobListCard({super.key, required this.job, required this.onTap, this.onToggleSave, this.showStatus = false});

  final Job job;
  final VoidCallback onTap;
  final VoidCallback? onToggleSave;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = PageAccent.jobs.of(context);
    final j = job;
    final muted = theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final deadline = JobDeadlinePill.of(j);

    return Opacity(
      opacity: j.isExpired ? 0.6 : 1,
      child: PremiumCard(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 14, onToggleSave == null ? 14 : 4, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              LogoTile(path: j.companyLogo, seed: j.companyName ?? j.title, icon: Icons.business_center_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    j.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
                  ),
                  if (j.companyName != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        j.companyName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: accent, fontWeight: FontWeight.w600),
                      ),
                    ),
                ]),
              ),
              if (onToggleSave != null) SaveButton(listing: j, onPressed: onToggleSave!),
            ]),
            if (j.salaryText != null) ...[
              const SizedBox(height: 10),
              _Salary(text: j.salaryText!),
            ],
            if (j.jobType != null || j.workMode != null || j.experienceText != null) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (j.jobType != null) AccentChip(icon: Icons.badge_outlined, label: tr(j.jobType!), color: accent),
                if (j.workMode != null) InfoPill(icon: Icons.laptop_chromebook_outlined, label: tr(j.workMode!)),
                if (j.experienceText != null) InfoPill(icon: Icons.trending_up, label: j.experienceText!),
              ]),
            ],
            Padding(
              padding: EdgeInsets.only(top: 12, bottom: 10, right: onToggleSave == null ? 0 : 10),
              child: Divider(height: 1, color: scheme.outlineVariant),
            ),
            Padding(
              padding: EdgeInsets.only(right: onToggleSave == null ? 0 : 10),
              child: Row(children: [
                Icon(Icons.place_outlined, size: 14, color: scheme.onSurfaceVariant),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    [j.locationText ?? tr('Location not specified'), if (j.createdAt != null) timeAgo(j.createdAt!)].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ),
                if (deadline != null) ...[const SizedBox(width: 8), deadline],
              ]),
            ),
            if (showStatus) ...[
              const SizedBox(height: 10),
              StatusChip(status: j.status, reason: j.rejectionReason),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Grid card: an indigo header band with the company logo overlapping it,
/// then title, company, salary, chips and a location / deadline footer.
class JobGridCard extends StatelessWidget {
  const JobGridCard({super.key, required this.job, required this.onTap, this.onToggleSave, this.showStatus = false});

  final Job job;
  final VoidCallback onTap;
  final VoidCallback? onToggleSave;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = PageAccent.jobs.of(context);
    final j = job;
    final deadline = JobDeadlinePill.of(j);

    return Opacity(
      opacity: j.isExpired ? 0.6 : 1,
      child: GridCard(
        onTap: onTap,
        coverAspectRatio: 2.6,
        cover: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [accent.withValues(alpha: 0.22), accent.withValues(alpha: 0.06)],
            ),
          ),
          child: Stack(children: [
            if (onToggleSave != null)
              Positioned(
                right: 2,
                top: 2,
                child: SaveButton(listing: j, onPressed: onToggleSave!),
              ),
          ]),
        ),
        overlap: LogoTile(
          path: j.companyLogo,
          seed: j.companyName ?? j.title,
          icon: Icons.business_center_outlined,
          ring: true,
        ),
        footer: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Divider(height: 1, color: scheme.outlineVariant),
          const SizedBox(height: 8),
          if (j.locationText != null) IconLine(icon: Icons.place_outlined, text: j.locationText!),
          if (deadline != null) ...[const SizedBox(height: 6), deadline],
          if (showStatus) ...[const SizedBox(height: 8), StatusChip(status: j.status, reason: j.rejectionReason)],
        ]),
        children: [
          Text(
            j.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
          ),
          if (j.companyName != null) IconLine(icon: Icons.apartment_outlined, text: j.companyName!, color: accent),
          if (j.createdAt != null) IconLine(icon: Icons.schedule, text: timeAgo(j.createdAt!)),
          if (j.salaryText != null) ...[
            const SizedBox(height: 8),
            _Salary(text: j.salaryText!, compact: true),
          ],
          if (j.jobType != null || j.workMode != null) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (j.jobType != null) AccentChip(label: tr(j.jobType!), color: accent),
              if (j.workMode != null) InfoPill(icon: Icons.laptop_chromebook_outlined, label: tr(j.workMode!)),
            ]),
          ],
        ],
      ),
    );
  }
}

/// Salary in bold green — the fact job seekers scan for first.
class _Salary extends StatelessWidget {
  const _Salary({required this.text, this.compact = false});

  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final green = theme.brightness == Brightness.dark ? const Color(0xFF4ADE80) : AppColors.success;
    return Row(children: [
      Icon(Icons.payments_outlined, size: compact ? 15 : 17, color: green),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          text,
          maxLines: compact ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: (compact ? theme.textTheme.labelMedium : theme.textTheme.titleSmall)
              ?.copyWith(color: green, fontWeight: FontWeight.w700),
        ),
      ),
    ]);
  }
}

/// "Expired" (grey), "Closing soon" (orange) or "N days left" (indigo,
/// within a month of the deadline).
class JobDeadlinePill extends StatelessWidget {
  const JobDeadlinePill._({required this.label, required this.icon, this.color});

  final String label;

  /// Null: the jobs accent for the current theme.
  final Color? color;
  final IconData icon;

  static Widget? of(Job job, {DateTime? now}) {
    if (job.isExpired) return JobDeadlinePill._(label: tr('Expired'), color: AppColors.stone500, icon: Icons.block);
    if (job.isClosingSoon) {
      return JobDeadlinePill._(label: tr('Closing soon'), color: _closingSoon, icon: Icons.timer_outlined);
    }
    final days = job.daysLeft(now: now);
    if (days == null || days > 30) return null;
    return JobDeadlinePill._(label: daysLeftLabel(days), icon: Icons.event_available_outlined);
  }

  @override
  Widget build(BuildContext context) => AccentChip(icon: icon, label: label, color: color ?? PageAccent.jobs.of(context));
}
