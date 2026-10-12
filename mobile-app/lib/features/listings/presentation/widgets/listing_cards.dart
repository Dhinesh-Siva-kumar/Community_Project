import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/grid_card.dart';
import '../../../../core/widgets/network_image_box.dart';
import '../../domain/listing.dart';

/// Card for any listing kind, with a save (bookmark) button and, on "Mine",
/// the moderation status.
class ListingCard extends StatelessWidget {
  const ListingCard({
    super.key,
    required this.listing,
    required this.onTap,
    this.onToggleSave,
    this.showStatus = false,
  });

  final Listing listing;
  final VoidCallback onTap;

  /// Null hides the bookmark (admin views).
  final VoidCallback? onToggleSave;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);

    final (Widget leading, String title, List<String> lines, List<String> badges) = switch (listing) {
      final Job j => (
          _Thumb(path: j.companyLogo, icon: Icons.business_center_outlined),
          j.title,
          [
            ?j.companyName,
            [?j.locationText, if (j.createdAt != null) timeAgo(j.createdAt!)].join(' · '),
            ?j.salaryText,
          ],
          [?j.jobType, ?j.workMode, if (j.isClosingSoon) 'Closing soon', if (j.isExpired) 'Expired'],
        ),
      final Business b => (
          _Thumb(path: b.logo, icon: Icons.storefront_outlined),
          b.name,
          [?b.categoryName, ?b.locationText],
          const <String>[],
        ),
      final Event e => (
          EventDateTile(date: e.eventDate),
          e.title,
          [?e.whenText, e.placeText],
          [?e.category, ?e.mode],
        ),
      _ => (const SizedBox.shrink(), '', const <String>[], const <String>[]),
    };

    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    for (final line in lines.where((l) => l.isNotEmpty))
                      Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted),
                    if (badges.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 4, children: [for (final b in badges) SmallBadge(b)]),
                    ],
                    if (showStatus) ...[
                      const SizedBox(height: 6),
                      StatusChip(status: listing.status, reason: listing.rejectionReason),
                    ],
                  ],
                ),
              ),
              if (onToggleSave == null)
                const SizedBox(width: 8)
              else
              IconButton(
                tooltip: listing.isSaved ? 'Remove from saved' : 'Save',
                onPressed: onToggleSave,
                icon: Icon(
                  listing.isSaved ? Icons.bookmark : Icons.bookmark_border,
                  color: listing.isSaved ? AppColors.primaryDarker : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.path, required this.icon});

  final String? path;
  final IconData icon;

  @override
  Widget build(BuildContext context) => NetworkImageBox(
        path: path,
        width: 52,
        height: 52,
        borderRadius: BorderRadius.circular(12),
        fallbackIcon: icon,
      );
}

/// "OCT / 12" tile for events.
class EventDateTile extends StatelessWidget {
  const EventDateTile({super.key, required this.date});

  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    const violet = Color(0xFF7C3AED);
    return Container(
      width: 52,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: violet.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            date == null ? 'TBA' : DateFormat('MMM').format(date!).toUpperCase(),
            style: const TextStyle(color: violet, fontSize: 11, fontWeight: FontWeight.w700),
          ),
          if (date != null)
            Text(
              tr('${date!.day}'),
              style: const TextStyle(color: violet, fontSize: 20, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}

class SmallBadge extends StatelessWidget {
  const SmallBadge(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
    );
  }
}

/// Moderation status pill (+ admin reason) for the user's own listings.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, this.reason});

  final String status;
  final String? reason;

  static Color colorOf(String status) => switch (status) {
        'PENDING' => AppColors.primaryDarker,
        'NEEDS_INFO' => const Color(0xFF7C3AED),
        'REJECTED' => AppColors.error,
        _ => AppColors.success,
      };

  @override
  Widget build(BuildContext context) {
    final color = colorOf(status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            statusLabel(status),
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        if (reason != null && reason!.isNotEmpty && status != 'APPROVED')
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(tr('Admin note: $reason'), style: TextStyle(color: color, fontSize: 12)),
          ),
      ],
    );
  }
}

/// Grid card for any listing kind: cover (event / business photo, else a
/// seeded gradient) with badges and the bookmark, the logo overlapping it
/// (jobs / business), the key facts, and the moderation status when shown.
class ListingGridTile extends StatelessWidget {
  const ListingGridTile({
    super.key,
    required this.listing,
    required this.onTap,
    this.onToggleSave,
    this.showStatus = false,
  });

  final Listing listing;
  final VoidCallback onTap;

  /// Null hides the bookmark (admin views).
  final VoidCallback? onToggleSave;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l = listing;

    final bookmark = onToggleSave == null
        ? null
        : CoverIconButton(
            tooltip: l.isSaved ? 'Remove from saved' : 'Save',
            icon: l.isSaved ? Icons.bookmark : Icons.bookmark_border,
            color: l.isSaved ? AppColors.primary : null,
            onPressed: onToggleSave!,
          );
    Widget title(String text) => Text(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
        );
    Widget pills(List<Widget> items) => items.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(spacing: 6, runSpacing: 6, children: items),
          );
    final status = showStatus ? StatusChip(status: l.status, reason: l.rejectionReason) : null;

    return switch (l) {
      final Job j => GridCard(
          onTap: onTap,
          cover: CoverArt(
            path: null,
            seed: j.companyName ?? j.title,
            icon: Icons.work_outline_rounded,
            action: bookmark,
            badges: [
              if (j.isExpired)
                CoverBadge(icon: Icons.block, label: tr('Expired'), color: scheme.outline)
              else if (j.isClosingSoon)
                CoverBadge(icon: Icons.timer_outlined, label: tr('Closing soon'), color: const Color(0xFFEA580C)),
            ],
          ),
          overlap: _Logo(path: j.companyLogo, seed: j.companyName ?? j.title, icon: Icons.business_center_outlined),
          footer: status,
          children: [
            title(j.title),
            if (j.companyName != null) IconLine(icon: Icons.apartment_outlined, text: j.companyName!, color: scheme.primary),
            if (j.locationText != null) IconLine(icon: Icons.place_outlined, text: j.locationText!),
            if (j.createdAt != null) IconLine(icon: Icons.schedule, text: timeAgo(j.createdAt!)),
            pills([
              if (j.salaryText != null) InfoPill(icon: Icons.payments_outlined, label: j.salaryText!, color: AppColors.success),
              if (j.jobType != null) InfoPill(icon: Icons.badge_outlined, label: tr(j.jobType!)),
              if (j.workMode != null) InfoPill(icon: Icons.laptop_chromebook_outlined, label: tr(j.workMode!)),
            ]),
          ],
        ),
      final Business b => GridCard(
          onTap: onTap,
          cover: CoverArt(
            path: b.images.isEmpty ? null : b.images.first,
            seed: b.name,
            icon: Icons.storefront_rounded,
            action: bookmark,
          ),
          overlap: _Logo(path: b.logo, seed: b.name, icon: Icons.storefront_outlined),
          footer: status,
          children: [
            title(b.name),
            if (b.categoryName != null) IconLine(icon: Icons.local_offer_outlined, text: b.categoryName!, color: scheme.primary),
            if (b.locationText != null) IconLine(icon: Icons.place_outlined, text: b.locationText!),
            if (b.description?.isNotEmpty ?? false) ...[
              const SizedBox(height: 6),
              Text(
                b.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            pills([
              if (b.phone?.isNotEmpty ?? false) InfoPill(icon: Icons.call_outlined, label: tr('Call')),
              if (b.website?.isNotEmpty ?? false) InfoPill(icon: Icons.language, label: tr('Website')),
            ]),
          ],
        ),
      final Event e => GridCard(
          onTap: onTap,
          cover: CoverArt(
            path: e.images.isEmpty ? null : e.images.first,
            seed: e.title,
            icon: Icons.event_rounded,
            action: bookmark,
            badges: [
              if (e.mode != null)
                CoverBadge(
                  icon: e.isOnline ? Icons.videocam_outlined : Icons.groups_outlined,
                  label: tr(e.mode!),
                  color: const Color(0xFF7C3AED),
                ),
            ],
            bottomLeft: _CoverDate(date: e.eventDate),
          ),
          footer: status,
          children: [
            title(e.title),
            if (e.whenText != null) IconLine(icon: Icons.schedule, text: e.whenText!, maxLines: 2),
            if (e.placeText.isNotEmpty)
              IconLine(icon: e.isOnline ? Icons.videocam_outlined : Icons.place_outlined, text: e.placeText),
            pills([
              if (e.category != null) InfoPill(icon: Icons.local_offer_outlined, label: e.category!, color: scheme.primary),
            ]),
          ],
        ),
      _ => GridCard(onTap: onTap, cover: const SizedBox(), children: const []),
    };
  }
}

/// Company / business logo overlapping the cover: image, or initials on the
/// item's gradient, in a rounded square with a surface-coloured ring.
class _Logo extends StatelessWidget {
  const _Logo({required this.path, required this.seed, required this.icon});

  final String? path;
  final String seed;
  final IconData icon;

  static const size = 48.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final words = seed.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final initials = words.take(2).map((w) => w.characters.first.toUpperCase()).join();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.surface, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: path == null || path!.isEmpty
          ? DecoratedBox(
              decoration: BoxDecoration(gradient: coverGradient(seed), borderRadius: BorderRadius.circular(11)),
              child: Center(
                child: Text(
                  initials,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
            )
          : NetworkImageBox(path: path, borderRadius: BorderRadius.circular(11), fallbackIcon: icon),
    );
  }
}

/// White "OCT / 12" tile on an event cover.
class _CoverDate extends StatelessWidget {
  const _CoverDate({required this.date});

  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    const violet = Color(0xFF6D28D9);
    return Container(
      width: 46,
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
          date == null ? 'TBA' : DateFormat('MMM').format(date!).toUpperCase(),
          textScaler: TextScaler.noScaling,
          style: const TextStyle(color: violet, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5),
        ),
        if (date != null)
          Text(
            '${date!.day}',
            textScaler: TextScaler.noScaling,
            style: const TextStyle(color: Color(0xFF1C1917), fontSize: 18, fontWeight: FontWeight.w800, height: 1.1),
          ),
      ]),
    );
  }
}
