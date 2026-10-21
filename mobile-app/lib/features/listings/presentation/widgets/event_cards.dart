import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/theme/page_accent.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/grid_card.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../domain/listing.dart';
import 'listing_cards.dart';

/// "Ticket" list card: a violet date stub (weekday, day, month) torn off
/// by a perforated edge, then title, time, place and a relative-day pill.
/// Past events are dimmed.
class EventTicketCard extends StatelessWidget {
  const EventTicketCard({super.key, required this.event, required this.onTap, this.onToggleSave, this.showStatus = false});

  final Event event;
  final VoidCallback onTap;
  final VoidCallback? onToggleSave;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = PageAccent.events.of(context);
    final e = event;
    final days = e.daysUntilEvent();
    final time = [?e.eventTime, ?e.eventEndTime].join(' – ');

    return Opacity(
      opacity: days != null && days < 0 ? 0.65 : 1,
      child: PremiumCard(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _DateStub(date: e.eventDate),
            SizedBox(
              width: 14,
              child: CustomPaint(
                painter: _PerforationPainter(
                  line: scheme.outlineVariant,
                  notch: theme.scaffoldBackgroundColor,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(2, 12, onToggleSave == null ? 12 : 0, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    e.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
                  ),
                  if (time.isNotEmpty) IconLine(icon: Icons.schedule, text: time),
                  IconLine(icon: e.isOnline ? Icons.videocam_outlined : Icons.place_outlined, text: tr(e.placeText)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    ?RelativeDayPill.of(e),
                    if (e.category != null) AccentChip(label: e.category!, color: accent),
                    if (e.mode != null && !e.isOnline)
                      InfoPill(icon: Icons.groups_outlined, label: tr(e.mode!)),
                  ]),
                  if (showStatus) ...[
                    const SizedBox(height: 8),
                    StatusChip(status: e.status, reason: e.rejectionReason),
                  ],
                ]),
              ),
            ),
            if (onToggleSave != null)
              Align(alignment: Alignment.topCenter, child: SaveButton(listing: e, onPressed: onToggleSave!)),
          ]),
        ),
      ),
    );
  }
}

/// Poster-style grid card: tall image (or gradient) with the date tile,
/// mode badge and title over it, then time, place and a relative-day pill.
class EventPosterCard extends StatelessWidget {
  const EventPosterCard({super.key, required this.event, required this.onTap, this.onToggleSave, this.showStatus = false});

  final Event event;
  final VoidCallback onTap;
  final VoidCallback? onToggleSave;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = event;
    final days = e.daysUntilEvent();
    final pill = RelativeDayPill.of(e);

    return Opacity(
      opacity: days != null && days < 0 ? 0.65 : 1,
      child: GridCard(
        onTap: onTap,
        coverAspectRatio: 1.05,
        cover: Stack(fit: StackFit.expand, children: [
          CoverArt(
            path: e.images.isEmpty ? null : e.images.first,
            seed: e.title,
            icon: Icons.event_rounded,
            action: onToggleSave == null ? null : SaveButton(listing: e, onPressed: onToggleSave!, onCover: true),
            badges: [CoverDateTile(date: e.eventDate)],
          ),
          // Stronger scrim so the white title stays readable on any photo.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xB3000000)],
                stops: [0.45, 1],
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (e.mode != null) ...[
                CoverBadge(
                  icon: e.isOnline ? Icons.videocam_outlined : Icons.groups_outlined,
                  label: tr(e.mode!),
                  color: PageAccent.events.light,
                ),
                const SizedBox(height: 6),
              ],
              Text(
                e.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  shadows: const [Shadow(color: Color(0x66000000), blurRadius: 6)],
                ),
              ),
            ]),
          ),
        ]),
        footer: pill == null && !showStatus
            ? null
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ?pill,
                if (showStatus) ...[
                  if (pill != null) const SizedBox(height: 8),
                  StatusChip(status: e.status, reason: e.rejectionReason),
                ],
              ]),
        children: [
          if (e.whenText != null) IconLine(icon: Icons.schedule, text: e.whenText!, maxLines: 2),
          IconLine(icon: e.isOnline ? Icons.videocam_outlined : Icons.place_outlined, text: tr(e.placeText)),
          if (e.category != null) ...[
            const SizedBox(height: 8),
            AccentChip(label: e.category!, color: PageAccent.events.of(context)),
          ],
        ],
      ),
    );
  }
}

/// "Today" (solid violet), "Tomorrow" / "In 5 days" (tinted) or "Past"
/// (grey); nothing without a date.
class RelativeDayPill extends StatelessWidget {
  const RelativeDayPill._(this.days);

  final int days;

  static Widget? of(Event e, {DateTime? now}) {
    final days = e.daysUntilEvent(now: now);
    return days == null ? null : RelativeDayPill._(days);
  }

  @override
  Widget build(BuildContext context) {
    final accent = PageAccent.events.of(context);
    final scheme = Theme.of(context).colorScheme;
    return AccentChip(
      icon: days < 0 ? Icons.history : Icons.event_available_outlined,
      label: relativeDayLabel(days),
      color: days < 0 ? scheme.onSurfaceVariant : accent,
      solid: days == 0,
    );
  }
}

/// Violet gradient ticket stub: "SAT / 12 / OCT".
class _DateStub extends StatelessWidget {
  const _DateStub({required this.date});

  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(color: Color(0xE6FFFFFF), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8);
    final d = date;
    return Container(
      width: 72,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
        ),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (d == null)
          const Text('TBA', textScaler: TextScaler.noScaling, style: small)
        else ...[
          Text(DateFormat('EEE').format(d).toUpperCase(), textScaler: TextScaler.noScaling, style: small),
          Text(
            '${d.day}',
            textScaler: TextScaler.noScaling,
            style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, height: 1.15),
          ),
          Text(DateFormat('MMM').format(d).toUpperCase(), textScaler: TextScaler.noScaling, style: small),
        ],
      ]),
    );
  }
}

/// Dashed vertical tear line with half-circle notches cut into the card's
/// top and bottom edges.
class _PerforationPainter extends CustomPainter {
  const _PerforationPainter({required this.line, required this.notch});

  final Color line;
  final Color notch;

  @override
  void paint(Canvas canvas, Size size) {
    const r = 7.0;
    final x = size.width / 2;
    final dash = Paint()
      ..color = line
      ..strokeWidth = 1.5;
    for (var y = r + 4; y < size.height - r - 4; y += 7) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 3.5), dash);
    }
    final fill = Paint()..color = notch;
    canvas
      ..drawCircle(Offset(x, 0), r, fill)
      ..drawCircle(Offset(x, size.height), r, fill);
  }

  @override
  bool shouldRepaint(_PerforationPainter old) => old.line != line || old.notch != notch;
}
