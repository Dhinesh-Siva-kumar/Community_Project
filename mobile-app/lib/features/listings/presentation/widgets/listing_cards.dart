import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/grid_card.dart';
import '../../domain/listing.dart';
import 'business_cards.dart';
import 'event_cards.dart';
import 'job_cards.dart';

/// List card for any listing kind — each kind has its own design
/// ([JobListCard], [BusinessListCard], [EventTicketCard]), with a save
/// (bookmark) button and, on "Mine" / admin, the moderation status.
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
  Widget build(BuildContext context) => switch (listing) {
        final Job j => JobListCard(job: j, onTap: onTap, onToggleSave: onToggleSave, showStatus: showStatus),
        final Business b => BusinessListCard(business: b, onTap: onTap, onToggleSave: onToggleSave, showStatus: showStatus),
        final Event e => EventTicketCard(event: e, onTap: onTap, onToggleSave: onToggleSave, showStatus: showStatus),
        _ => const SizedBox.shrink(),
      };
}

/// Grid card for any listing kind ([JobGridCard], [BusinessGridCard],
/// [EventPosterCard]).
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
  Widget build(BuildContext context) => switch (listing) {
        final Job j => JobGridCard(job: j, onTap: onTap, onToggleSave: onToggleSave, showStatus: showStatus),
        final Business b => BusinessGridCard(business: b, onTap: onTap, onToggleSave: onToggleSave, showStatus: showStatus),
        final Event e => EventPosterCard(event: e, onTap: onTap, onToggleSave: onToggleSave, showStatus: showStatus),
        _ => const SizedBox.shrink(),
      };
}

/// Bookmark for a listing card. [onCover] uses the translucent round style
/// for images.
class SaveButton extends StatelessWidget {
  const SaveButton({super.key, required this.listing, required this.onPressed, this.onCover = false});

  final Listing listing;
  final VoidCallback onPressed;
  final bool onCover;

  @override
  Widget build(BuildContext context) {
    final saved = listing.isSaved;
    final tooltip = saved ? 'Remove from saved' : 'Save';
    final icon = saved ? Icons.bookmark : Icons.bookmark_border;
    if (onCover) {
      return CoverIconButton(
        tooltip: tooltip,
        icon: icon,
        color: saved ? AppColors.primary : null,
        onPressed: onPressed,
      );
    }
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, color: saved ? AppColors.primaryDarker : Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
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

/// White "OCT / 12" tile on an event cover.
class CoverDateTile extends StatelessWidget {
  const CoverDateTile({super.key, required this.date});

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
