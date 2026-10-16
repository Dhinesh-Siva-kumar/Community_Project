import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/page_accent.dart';
import '../../../../core/utils/launcher.dart';
import '../../../../core/widgets/grid_card.dart';
import '../../../../core/widgets/network_image_box.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../domain/listing.dart';
import 'listing_cards.dart';

/// "Storefront" list card: a square photo, name and category, whether it's
/// open now, the location and quick Call / WhatsApp / Directions actions.
class BusinessListCard extends StatelessWidget {
  const BusinessListCard({
    super.key,
    required this.business,
    required this.onTap,
    this.onToggleSave,
    this.showStatus = false,
  });

  final Business business;
  final VoidCallback onTap;
  final VoidCallback? onToggleSave;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = PageAccent.business.of(context);
    final b = business;
    final photo = b.images.isNotEmpty ? b.images.first : b.logo;
    final actions = businessActions(context, b);

    return PremiumCard(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 12, onToggleSave == null ? 12 : 4, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          photo == null || photo.isEmpty
              ? LogoTile(path: null, seed: b.name, icon: Icons.storefront_outlined, size: 88)
              : NetworkImageBox(
                  path: photo,
                  width: 88,
                  height: 88,
                  borderRadius: BorderRadius.circular(16),
                  fallbackIcon: Icons.storefront_outlined,
                ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                b.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (b.categoryName != null) AccentChip(icon: Icons.local_offer_outlined, label: b.categoryName!, color: accent),
                ?OpenStatusLabel.of(b),
              ]),
              if (b.locationText != null) ...[
                const SizedBox(height: 4),
                IconLine(icon: Icons.place_outlined, text: b.locationText!),
              ],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: actions),
              ],
              if (showStatus) ...[
                const SizedBox(height: 8),
                StatusChip(status: b.status, reason: b.rejectionReason),
              ],
            ]),
          ),
          if (onToggleSave != null) SaveButton(listing: b, onPressed: onToggleSave!),
        ]),
      ),
    );
  }
}

/// Grid card: photo cover with the category and open-now badges, the logo
/// overlapping it, name, location, a short description and quick actions.
class BusinessGridCard extends StatelessWidget {
  const BusinessGridCard({
    super.key,
    required this.business,
    required this.onTap,
    this.onToggleSave,
    this.showStatus = false,
  });

  final Business business;
  final VoidCallback onTap;
  final VoidCallback? onToggleSave;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final b = business;
    final open = b.openStatus(DateTime.now());
    final actions = businessActions(context, b);

    return GridCard(
      onTap: onTap,
      coverAspectRatio: 1.5,
      cover: CoverArt(
        path: b.images.isEmpty ? null : b.images.first,
        seed: b.name,
        icon: Icons.storefront_rounded,
        action: onToggleSave == null ? null : SaveButton(listing: b, onPressed: onToggleSave!, onCover: true),
        badges: [
          if (open == OpenStatus.open)
            CoverBadge(icon: Icons.circle, label: tr('Open now'), color: AppColors.success)
          else if (open == OpenStatus.closed)
            CoverBadge(icon: Icons.circle_outlined, label: tr('Closed'), color: AppColors.stone600),
        ],
        bottomRight: b.categoryName == null
            ? null
            : CoverBadge(label: b.categoryName!, color: PageAccent.business.light),
      ),
      overlap: LogoTile(path: b.logo, seed: b.name, icon: Icons.storefront_outlined, size: 46, ring: true),
      footer: actions.isEmpty && !showStatus
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (actions.isNotEmpty) Wrap(spacing: 6, runSpacing: 6, children: actions),
              if (showStatus) ...[
                if (actions.isNotEmpty) const SizedBox(height: 8),
                StatusChip(status: b.status, reason: b.rejectionReason),
              ],
            ]),
      children: [
        Text(
          b.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
        ),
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
      ],
    );
  }
}

/// Call / WhatsApp / Directions buttons for whatever contact data exists.
List<Widget> businessActions(BuildContext context, Business b) {
  final accent = PageAccent.business.of(context);
  final hasPlace = (b.mapsLink?.isNotEmpty ?? false) ||
      (b.latitude != null && b.longitude != null) ||
      (b.address?.isNotEmpty ?? false);
  return [
    if (b.phone?.isNotEmpty ?? false)
      RoundAction(
        icon: Icons.call_outlined,
        tooltip: tr('Call'),
        color: accent,
        onPressed: () => openExternal(context, telUri(b.phone!)),
      ),
    if (b.whatsapp?.isNotEmpty ?? false)
      RoundAction(
        icon: Icons.chat_outlined,
        tooltip: tr('WhatsApp'),
        color: const Color(0xFF16A34A),
        onPressed: () => openExternal(context, whatsappUri(b.whatsapp!)),
      ),
    if (hasPlace)
      RoundAction(
        icon: Icons.directions_outlined,
        tooltip: tr('Directions'),
        color: const Color(0xFF2563EB),
        onPressed: () => openExternal(
          context,
          mapsUri(mapsLink: b.mapsLink, address: b.fullAddress, lat: b.latitude, lng: b.longitude),
        ),
      ),
  ];
}

/// "● Open now" (green) / "● Closed" (red); nothing when hours are unknown.
class OpenStatusLabel extends StatelessWidget {
  const OpenStatusLabel._(this.open);

  final bool open;

  static Widget? of(Business b, {DateTime? now}) => switch (b.openStatus(now ?? DateTime.now())) {
        OpenStatus.open => const OpenStatusLabel._(true),
        OpenStatus.closed => const OpenStatusLabel._(false),
        OpenStatus.unknown => null,
      };

  @override
  Widget build(BuildContext context) {
    final color = open ? AppColors.success : Theme.of(context).colorScheme.error;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.circle, size: 8, color: color),
      const SizedBox(width: 4),
      Text(
        tr(open ? 'Open now' : 'Closed'),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    ]);
  }
}
