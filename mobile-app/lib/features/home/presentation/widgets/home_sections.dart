import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/widgets/async_section.dart';
import '../../../../core/widgets/network_image_box.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../listings/domain/listing.dart';
import '../../domain/entities/home_entities.dart';
import '../controllers/home_providers.dart';

/// "Latest Opportunities" — hidden when there are no jobs.
class LatestJobsSection extends ConsumerWidget {
  const LatestJobsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(latestJobsProvider);
    if (jobs.hasValue && jobs.requireValue.isEmpty) {
      return const SizedBox.shrink();
    }
    return SectionCard(
      title: tr('Latest Opportunities'),
      icon: Icons.work_outline,
      iconColor: const Color(0xFF0D9488),
      action: TextButton(
        onPressed: () => context.go(AppRoutes.jobs),
        child: Text(tr('View all')),
      ),
      child: AsyncSection(
        value: jobs,
        onRetry: () => ref.invalidate(latestJobsProvider),
        data: (list) => Column(
          children: [
            for (final (i, job) in list.indexed) ...[
              if (i > 0) const Divider(height: 20),
              _JobRow(job: job),
            ],
          ],
        ),
      ),
    );
  }
}

class _JobRow extends StatelessWidget {
  const _JobRow({required this.job});

  final JobSummary job;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final details = [
      ?job.companyName,
      ?job.locationText,
      if (job.createdAt != null) timeAgo(job.createdAt!),
    ].join(' · ');

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.push(AppRoutes.listingDetail(ListingKind.jobs, job.id)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NetworkImageBox(
            path: job.companyLogo,
            width: 44,
            height: 44,
            borderRadius: BorderRadius.circular(10),
            fallbackIcon: Icons.business_center_outlined,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      job.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (job.workMode != null && job.workMode!.isNotEmpty)
                      _Badge(job.workMode!),
                  ],
                ),
                if (details.isNotEmpty) Text(details, style: muted),
                if (job.salaryText != null)
                  Text(
                    job.salaryText!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Suggested communities with a Join button — hidden when empty.
class SuggestedCommunitiesSection extends ConsumerStatefulWidget {
  const SuggestedCommunitiesSection({super.key});

  @override
  ConsumerState<SuggestedCommunitiesSection> createState() =>
      _SuggestedCommunitiesSectionState();
}

class _SuggestedCommunitiesSectionState
    extends ConsumerState<SuggestedCommunitiesSection> {
  final _joining = <String>{};

  Future<void> _join(CommunitySuggestion c) async {
    setState(() => _joining.add(c.id));
    try {
      await ref.read(suggestedCommunitiesProvider.notifier).join(c.id);
      if (mounted) context.showSnack(tr('Joined ${c.name}'));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } finally {
      if (mounted) setState(() => _joining.remove(c.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final communities = ref.watch(suggestedCommunitiesProvider);
    if (communities.hasValue && communities.requireValue.isEmpty) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);

    return SectionCard(
      title: tr('Communities for you'),
      icon: Icons.groups_outlined,
      action: TextButton(
        onPressed: () => context.go(AppRoutes.community),
        child: Text(tr('View all')),
      ),
      child: AsyncSection(
        value: communities,
        onRetry: () => ref.invalidate(suggestedCommunitiesProvider),
        data: (list) => Column(
          children: [
            for (final (i, c) in list.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.push(AppRoutes.communityDetail(c.id)),
                child: Row(
                  children: [
                    NetworkImageBox(
                      path: c.image,
                      width: 44,
                      height: 44,
                      borderRadius: BorderRadius.circular(10),
                      fallbackIcon: Icons.groups_outlined,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            [
                              '${c.memberCount} ${c.memberCount == 1 ? 'member' : 'members'}',
                              ?c.categoryName,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(72, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      onPressed: _joining.contains(c.id)
                          ? null
                          : () => _join(c),
                      child: _joining.contains(c.id)
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(tr('Join')),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Upcoming Events" in the user's country.
class UpcomingEventsSection extends ConsumerWidget {
  const UpcomingEventsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(upcomingEventsProvider);
    final theme = Theme.of(context);
    return SectionCard(
      title: tr('Upcoming Events'),
      icon: Icons.event_outlined,
      iconColor: const Color(0xFF7C3AED),
      action: TextButton(
        onPressed: () => context.push(AppRoutes.events),
        child: Text(tr('View all')),
      ),
      child: AsyncSection(
        value: events,
        onRetry: () => ref.invalidate(upcomingEventsProvider),
        data: (list) => list.isEmpty
            ? EmptyHint(
                icon: Icons.event_busy_outlined,
                message: tr('No upcoming events in your area yet.'),
              )
            : Column(
                children: [
                  for (final (i, e) in list.indexed) ...[
                    if (i > 0) const SizedBox(height: 12),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => context.push(AppRoutes.listingDetail(ListingKind.events, e.id)),
                      child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        EventDateBadge(date: e.eventDate),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (e.category != null && e.category!.isNotEmpty)
                                _Badge(e.category!),
                              Text(
                                e.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Row(
                                children: [
                                  Icon(
                                    e.isOnline
                                        ? Icons.videocam_outlined
                                        : Icons.place_outlined,
                                    size: 14,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      e.placeText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Month/day tile ("OCT 12") for an event.
class EventDateBadge extends StatelessWidget {
  const EventDateBadge({super.key, required this.date});

  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    const violet = Color(0xFF7C3AED);
    return Container(
      width: 48,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: violet.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            date == null
                ? 'TBA'
                : DateFormat('MMM').format(date!).toUpperCase(),
            style: const TextStyle(
              color: violet,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (date != null)
            Text(
              tr('${date!.day}'),
              style: const TextStyle(
                color: violet,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

/// "Featured Businesses" — hidden when there are none.
class FeaturedBusinessesSection extends ConsumerWidget {
  const FeaturedBusinessesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businesses = ref.watch(featuredBusinessesProvider);
    if (businesses.hasValue && businesses.requireValue.isEmpty) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return SectionCard(
      title: tr('Featured Businesses'),
      subtitle: tr('Newly listed in the directory'),
      icon: Icons.storefront_outlined,
      iconColor: const Color(0xFF2563EB),
      action: TextButton(
        onPressed: () => context.go(AppRoutes.business),
        child: Text(tr('Explore')),
      ),
      child: AsyncSection(
        value: businesses,
        onRetry: () => ref.invalidate(featuredBusinessesProvider),
        data: (list) => Column(
          children: [
            for (final (i, b) in list.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.push(AppRoutes.listingDetail(ListingKind.business, b.id)),
                child: Row(
                  children: [
                    NetworkImageBox(
                      path: b.logo,
                      width: 44,
                      height: 44,
                      borderRadius: BorderRadius.circular(10),
                      fallbackIcon: Icons.storefront_outlined,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (b.subtitle.isNotEmpty)
                            Text(
                              b.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
      ),
    );
  }
}
