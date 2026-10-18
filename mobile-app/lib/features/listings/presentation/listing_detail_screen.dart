import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/translation/translation.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/utils/launcher.dart';
import '../../../core/utils/share.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/network_image_box.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../data/listings_repository_impl.dart';
import '../domain/listing.dart';
import 'listing_controllers.dart';
import 'widgets/listing_cards.dart';

/// Detail page for a job, business or event.
class ListingDetailScreen extends ConsumerWidget {
  const ListingDetailScreen({super.key, required this.kind, required this.id, this.admin = false});

  final ListingKind kind;
  final String id;

  /// Admin view: read-only (no save / interest).
  final bool admin;

  Future<void> _run(BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = (kind: kind, id: id);
    final value = ref.watch(listingDetailProvider(target));
    final controller = ref.read(listingDetailProvider(target).notifier);
    final item = value.value;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr(_capitalise(kind.singular))),
        actions: [
          if (item != null && (admin || (item.ownerId != null && item.ownerId == ref.watch(currentUserProvider)?.id)))
            PopupMenuButton<String>(
              tooltip: tr('Manage'),
              onSelected: (a) => a == 'edit' ? _edit(context, ref, item) : _delete(context, ref, item),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: ListTile(leading: const Icon(Icons.edit_outlined), title: Text(tr('Edit')))),
                PopupMenuItem(value: 'delete', child: ListTile(leading: const Icon(Icons.delete_outline), title: Text(tr('Delete')))),
              ],
            ),
          if (item != null)
            IconButton(
              tooltip: tr('Share'),
              icon: const Icon(Icons.share_outlined),
              onPressed: () => shareItem(
                context,
                switch (kind) {
                  ListingKind.jobs => ShareType.job,
                  ListingKind.business => ShareType.business,
                  ListingKind.events => ShareType.event,
                },
                item.id,
              ),
            ),
          if (item != null && !admin)
            IconButton(
              tooltip: item.isSaved ? 'Remove from saved' : 'Save',
              onPressed: () => _run(context, controller.toggleSave),
              icon: Icon(
                item.isSaved ? Icons.bookmark : Icons.bookmark_border,
                color: item.isSaved ? AppColors.primaryDarker : null,
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: item != null
            ? ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: switch (item) {
                  final Job j => _job(context, j, admin ? null : () => _run(context, controller.toggleInterest)),
                  final Business b => _business(context, b),
                  final Event e => _event(context, e),
                  _ => const [],
                },
              )
            : value.hasError
                ? ErrorView(
                    message: AsyncSection.errorMessage(value.error),
                    onRetry: () => ref.invalidate(listingDetailProvider(target)),
                  )
                : const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, Listing item) async {
    final saved = await context.push<bool>(
      admin ? '/admin/${kind.api}/${Uri.encodeComponent(item.id)}/edit' : AppRoutes.editListing(kind, item.id),
      extra: item,
    );
    if (saved == true && context.mounted) {
      context.showSnack(tr('Saved — changes to a pending item go back to review.'));
      ref
        ..invalidate(listingDetailProvider((kind: kind, id: id)))
        ..invalidate(listingListProvider(kind));
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Listing item) async {
    final ok = await confirmAction(
      context,
      title: tr('Delete this ${kind.singular}?'),
      message: tr('It is removed for everyone. This cannot be undone.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(listingsRepositoryProvider).delete(kind, item.id);
      ref.invalidate(listingListProvider(kind));
      if (context.mounted) {
        context.showSnack(tr('Deleted'));
        context.pop();
      }
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.message, error: true);
    }
  }

  static String _capitalise(String s) => '${s[0].toUpperCase()}${s.substring(1)}';

  // ── Job ─────────────────────────────────────────────────────────────────

  List<Widget> _job(BuildContext context, Job j, VoidCallback? onInterest) {
    final apply = j.applicationUrl != null
        ? () => openExternal(context, webUri(j.applicationUrl!))
        : j.contactEmail != null
            ? () => openExternal(context, mailUri(j.contactEmail!, subject: 'Application: ${j.title}'))
            : null;
    return [
      _Title(
        leading: NetworkImageBox(
          path: j.companyLogo,
          width: 56,
          height: 56,
          borderRadius: BorderRadius.circular(12),
          fallbackIcon: Icons.business_center_outlined,
        ),
        title: j.title,
        subtitle: [?j.companyName, ?j.locationText].join(' · '),
      ),
      if (j.status != 'APPROVED') ...[
        const SizedBox(height: 8),
        StatusChip(status: j.status, reason: j.rejectionReason),
      ],
      const SizedBox(height: 12),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final b in [?j.jobType, ?j.workMode, ?j.shiftType]) SmallBadge(b),
        if (j.isClosingSoon) const SmallBadge('Closing soon'),
        if (j.isExpired) const SmallBadge('Applications closed'),
      ]),
      const SizedBox(height: 12),
      if (onInterest != null)
      Row(children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: j.isExpired ? null : apply,
            icon: const Icon(Icons.send_outlined),
            label: Text(tr('Apply')),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onInterest,
            icon: Icon(j.isInterested ? Icons.favorite : Icons.favorite_border, color: j.isInterested ? AppColors.error : null),
            label: Text(j.isInterested ? 'Interested' : "I'm interested"),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      _InfoCard(rows: [
        (Icons.payments_outlined, 'Salary', j.salaryText ?? (j.salaryHidden ? 'Not disclosed' : null)),
        (Icons.timeline, 'Experience', j.experienceText),
        (Icons.school_outlined, 'Education', j.education),
        (Icons.people_outline, 'Openings', j.openings?.toString()),
        (Icons.schedule, 'Hours', [?j.workStartTime, ?j.workEndTime].join(' – ').nullIfEmpty),
        (Icons.date_range_outlined, 'Working days', j.workingDays.join(', ').nullIfEmpty),
        (Icons.flight_outlined, 'Visa sponsorship', j.visaSponsorship),
        (Icons.event_busy_outlined, 'Apply by',
            j.applicationDeadline == null ? null : DateFormat('d MMM y').format(j.applicationDeadline!)),
        (Icons.place_outlined, 'Address', j.fullAddress),
        (Icons.person_outline, 'Posted by', [?j.postedBy, if (j.createdAt != null) timeAgo(j.createdAt!)].join(' · ').nullIfEmpty),
      ]),
      if (j.skills.isNotEmpty) ...[
        const _Heading('Skills'),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final s in j.skills) Chip(label: Text(s))]),
      ],
      ..._text('About the role', j.description),
      ..._text('Responsibilities', j.responsibilities),
      ..._text('Requirements', j.requirements),
      ..._text('Qualifications', j.qualifications),
      ..._text('Benefits', j.benefits),
      _ContactButtons(
        title: j.contactPerson == null ? 'Contact' : 'Contact ${j.contactPerson}',
        phone: j.contactPhone,
        email: j.contactEmail,
        website: j.companyWebsite,
      ),
    ];
  }

  // ── Business ────────────────────────────────────────────────────────────

  List<Widget> _business(BuildContext context, Business b) => [
        if (b.images.isNotEmpty) ...[_Gallery(images: b.images), const SizedBox(height: 12)],
        _Title(
          leading: NetworkImageBox(
            path: b.logo,
            width: 56,
            height: 56,
            borderRadius: BorderRadius.circular(12),
            fallbackIcon: Icons.storefront_outlined,
          ),
          title: b.name,
          subtitle: [?b.categoryName, ?b.locationText].join(' · '),
        ),
        if (b.status != 'APPROVED') ...[
          const SizedBox(height: 8),
          StatusChip(status: b.status, reason: b.rejectionReason),
        ],
        _ContactButtons(
          phone: b.phone,
          whatsapp: b.whatsapp,
          email: b.email,
          website: b.website,
          maps: b.fullAddress == null && b.mapsLink == null && b.latitude == null
              ? null
              : mapsUri(mapsLink: b.mapsLink, address: b.fullAddress, lat: b.latitude, lng: b.longitude),
        ),
        ..._text('About', b.description),
        const _Heading('Opening hours'),
        if (b.hours.isNotEmpty)
          _InfoCard(rows: [
            for (final d in Business.weekdays)
              (Icons.schedule, _dayName(d), b.hours[d]?.text ?? 'Closed'),
          ])
        else
          Text([?b.openingDaysText, ?b.openingHoursText].join('\n').nullIfEmpty ?? 'Not listed'),
        if (b.fullAddress != null) ...[
          const _Heading('Address'),
          Text(b.fullAddress!),
        ],
        if (b.menuImages.isNotEmpty) ...[
          const _Heading('Menu'),
          _Gallery(images: b.menuImages),
        ],
      ];

  static String _dayName(String d) => const {
        'MON': 'Monday', 'TUE': 'Tuesday', 'WED': 'Wednesday', 'THU': 'Thursday', //
        'FRI': 'Friday', 'SAT': 'Saturday', 'SUN': 'Sunday',
      }[d]!;

  // ── Event ───────────────────────────────────────────────────────────────

  List<Widget> _event(BuildContext context, Event e) => [
        if (e.images.isNotEmpty) ...[_Gallery(images: e.images), const SizedBox(height: 12)],
        _Title(
          leading: EventDateTile(date: e.eventDate),
          title: e.title,
          subtitle: [?e.category, ?e.mode].join(' · '),
        ),
        if (e.status != 'APPROVED') ...[
          const SizedBox(height: 8),
          StatusChip(status: e.status, reason: e.rejectionReason),
        ],
        const SizedBox(height: 8),
        _InfoCard(rows: [
          (Icons.event_outlined, 'When', e.whenText),
          (Icons.public, 'Time zone', e.timezone),
          (e.isOnline ? Icons.videocam_outlined : Icons.place_outlined, 'Where', e.placeText),
          (Icons.flag_outlined, 'Country', e.country),
          (Icons.person_outline, 'Organised by', e.postedBy),
        ]),
        if (e.locationLink != null || e.bookingUrl != null) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (e.bookingUrl != null)
              FilledButton.icon(
                onPressed: () => openExternal(context, webUri(e.bookingUrl!)),
                icon: const Icon(Icons.confirmation_number_outlined),
                label: Text(tr('Book / Register')),
              ),
            if (e.locationLink != null)
              OutlinedButton.icon(
                onPressed: () => openExternal(context, webUri(e.locationLink!)),
                icon: const Icon(Icons.link),
                label: Text(e.isOnline ? 'Join online' : 'Event link'),
              ),
          ]),
        ],
        if (!e.isOnline && (e.address != null || e.venue != null))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              onPressed: () => openExternal(context, mapsUri(address: [?e.venue, ?e.address, ?e.pincode].join(', '))),
              icon: const Icon(Icons.map_outlined),
              label: Text(tr('Open in Maps')),
            ),
          ),
        ..._text('About this event', e.description),
        _RelatedEvents(eventId: e.id),
      ];

  static List<Widget> _text(String heading, String? body) => body == null
      ? const []
      : [_Heading(heading), Text(body, style: const TextStyle(height: 1.45)), TranslateButton(text: body)];
}

/// "More events like this" (`GET /events/:id/related`); hidden when empty.
class _RelatedEvents extends ConsumerWidget {
  const _RelatedEvents({required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final related = ref.watch(relatedEventsProvider(eventId)).value ?? const [];
    if (related.isEmpty) return const SizedBox.shrink();
    final admin = GoRouterState.of(context).uri.path.startsWith('/admin');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _Heading('More events like this'),
      for (final e in related)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ListingCard(
            listing: e,
            onTap: () => context.push(AppRoutes.listingDetail(ListingKind.events, e.id, admin: admin)),
          ),
        ),
    ]);
  }
}

extension on String {
  String? get nullIfEmpty => trim().isEmpty ? null : this;
}

class _Title extends StatelessWidget {
  const _Title({required this.leading, required this.title, required this.subtitle});

  final Widget leading;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        leading,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleLarge),
              if (subtitle.isNotEmpty)
                Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 6),
        child: Text(tr(text), style: Theme.of(context).textTheme.titleMedium),
      );
}

/// Label/value rows; rows with no value are skipped.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.rows});

  final List<(IconData, String, String?)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = [for (final r in rows) if (r.$3 != null && r.$3!.isNotEmpty) r];
    if (shown.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final (icon, label, value) in shown)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(icon, color: theme.colorScheme.onSurfaceVariant),
            title: Text(label, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            subtitle: Text(value!, style: theme.textTheme.bodyMedium),
          ),
      ],
    );
  }
}

/// Call / WhatsApp / Email / Website / Maps buttons for whatever is known.
class _ContactButtons extends StatelessWidget {
  const _ContactButtons({this.title, this.phone, this.whatsapp, this.email, this.website, this.maps});

  final String? title, phone, whatsapp, email, website;
  final Uri? maps;

  @override
  Widget build(BuildContext context) {
    final buttons = [
      if (phone != null) (Icons.call_outlined, 'Call', telUri(phone!)),
      if (whatsapp != null) (Icons.chat_outlined, 'WhatsApp', whatsappUri(whatsapp!)),
      if (email != null) (Icons.mail_outline, 'Email', mailUri(email!)),
      if (website != null) (Icons.language, 'Website', webUri(website!)),
      if (maps != null) (Icons.map_outlined, 'Directions', maps!),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) _Heading(title!) else const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (icon, label, uri) in buttons)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => openExternal(context, uri),
                icon: Icon(icon, size: 18),
                label: Text(tr(label)),
              ),
          ],
        ),
      ],
    );
  }
}

/// Horizontal image strip.
class _Gallery extends StatelessWidget {
  const _Gallery({required this.images});

  final List<String> images;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 190,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: images.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => NetworkImageBox(
          path: images[i],
          width: images.length == 1 ? MediaQuery.sizeOf(context).width - 32 : 260,
          height: 190,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
