import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/network_image_box.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../community/domain/entities/community.dart';
import '../../feed/domain/entities/post.dart';
import '../../feed/presentation/widgets/post_card.dart';
import '../../feed/presentation/widgets/post_media.dart';
import '../../listings/domain/listing.dart';
import '../../listings/presentation/widgets/listing_cards.dart';
import '../data/approval_repository_impl.dart';
import '../domain/approval_repository.dart';
import 'approval_controllers.dart';

/// Admin Approval tab: Posts / Communities queues plus counts for the rest.
/// [initialTab] is `posts`, `communities` or `other` (from `?tab=`).
class ApprovalScreen extends ConsumerWidget {
  const ApprovalScreen({super.key, this.initialTab});

  final String? initialTab;

  /// `?tab=` values, in tab order.
  static const tabs = ['posts', 'communities', 'business', 'jobs', 'events', 'students', 'mentors'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    int? total<T>(ProviderListenable<AsyncValue<Paged<T>>> p) => ref.watch(p).value?.total;
    String label(String name, int? n) => n == null ? name : '$name ($n)';

    return DefaultTabController(
      length: tabs.length,
      initialIndex: tabs.indexOf(initialTab ?? '').clamp(0, tabs.length - 1),
      child: Column(
        children: [
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: label('Posts', total(pendingPostsProvider))),
              Tab(text: label('Communities', total(pendingCommunitiesProvider))),
              Tab(text: label('Business', total(pendingListingsProvider(ListingKind.business)))),
              Tab(text: label('Jobs', total(pendingListingsProvider(ListingKind.jobs)))),
              Tab(text: label('Events', total(pendingListingsProvider(ListingKind.events)))),
              Tab(text: label('Students', total(studentQueueProvider(false)))),
              Tab(text: label('Mentors', total(studentQueueProvider(true)))),
            ],
          ),
          const Expanded(
            child: TabBarView(children: [
              _PostsQueue(),
              _CommunitiesQueue(),
              _ListingQueue(kind: ListingKind.business),
              _ListingQueue(kind: ListingKind.jobs),
              _ListingQueue(kind: ListingKind.events),
              _StudentQueue(mentors: false),
              _StudentQueue(mentors: true),
            ]),
          ),
        ],
      ),
    );
  }
}

/// Runs approve / reject / request-info with the right dialog and feedback.
Future<void> _review(
  BuildContext context, {
  required String what,
  required ReviewAction action,
  required Future<void> Function(String? reason) send,
  bool rejectReasonRequired = false,
  String rejectWarning = 'The author is notified with your reason.',
}) async {
  String? reason;
  switch (action) {
    case ReviewAction.approve:
      final ok = await confirmAction(
        context,
        title: tr('Approve this $what?'),
        message: tr('It becomes visible to members right away and the author is notified.'),
        confirmLabel: tr('Approve'),
      );
      if (!ok) return;
    case ReviewAction.reject:
      reason = await showReasonDialog(
        context,
        title: tr('Reject this $what?'),
        message: rejectWarning,
        confirmLabel: tr('Reject'),
        destructive: true,
        mustProvide: rejectReasonRequired,
      );
      if (reason == null) return;
    case ReviewAction.requestInfo:
      reason = await showReasonDialog(
        context,
        title: tr('Request more information'),
        message: tr('Tell the author what to change. They can edit and resubmit.'),
        confirmLabel: tr('Send'),
        mustProvide: true,
      );
      if (reason == null) return;
  }
  if (!context.mounted) return;
  try {
    await send(reason);
    if (context.mounted) {
      context.showSnack(switch (action) {
        ReviewAction.approve => '${_cap(what)} approved',
        ReviewAction.reject => '${_cap(what)} rejected',
        ReviewAction.requestInfo => 'Request sent to the author',
      });
    }
  } on ApiException catch (e) {
    if (context.mounted) context.showSnack(e.message, error: true);
  }
}

String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// Reject / More info / Approve row shared by both queues.
class _ReviewButtons extends StatelessWidget {
  const _ReviewButtons({required this.onAction});

  final void Function(ReviewAction action) onAction;

  @override
  Widget build(BuildContext context) {
    const size = Size(0, 40);
    const padding = EdgeInsets.symmetric(horizontal: 12);
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 6,
      children: [
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
            minimumSize: size,
            padding: padding,
          ),
          onPressed: () => onAction(ReviewAction.reject),
          child: Text(tr('Reject')),
        ),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: size, padding: padding),
          onPressed: () => onAction(ReviewAction.requestInfo),
          child: Text(tr('More info')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: size, padding: padding),
          onPressed: () => onAction(ReviewAction.approve),
          child: Text(tr('Approve')),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: child,
    );
  }
}

// ── Posts ───────────────────────────────────────────────────────────────────

class _PostsQueue extends ConsumerWidget {
  const _PostsQueue();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PagedListView<Post>(
      provider: pendingPostsProvider,
      emptyIcon: Icons.task_alt,
      emptyMessage: tr('No posts waiting for review.'),
      itemBuilder: (context, post) => _PendingPostCard(
        key: ValueKey(post.id),
        post: post,
        onAction: (action) => _review(
          context,
          what: 'post',
          action: action,
          send: (reason) =>
              ref.read(pendingPostsProvider.notifier).review(post.id, action, reason: reason),
        ),
      ),
    );
  }
}

class _PendingPostCard extends StatefulWidget {
  const _PendingPostCard({super.key, required this.post, required this.onAction});

  final Post post;
  final void Function(ReviewAction action) onAction;

  @override
  State<_PendingPostCard> createState() => _PendingPostCardState();
}

class _PendingPostCardState extends State<_PendingPostCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final theme = Theme.of(context);
    final typeColor = PostCard.typeColor(post.type);
    final long = post.content.length > PostCard.collapseAfter;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppAvatar(name: post.author.name, imagePath: post.author.avatar, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            post.author.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        if (post.author.isTrusted) ...[
                          const SizedBox(width: 4),
                          Tooltip(
                            message: tr('Trusted member'),
                            child: const Icon(Icons.verified, size: 16, color: AppColors.primaryDarker),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      [
                        'in ${post.communityName}',
                        if (post.createdAt != null) timeAgo(post.createdAt!),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (typeColor != null)
                Text(
                  post.type.label,
                  style: TextStyle(color: typeColor, fontWeight: FontWeight.w600, fontSize: 12),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            post.content,
            maxLines: _expanded ? null : 6,
            overflow: _expanded ? null : TextOverflow.ellipsis,
          ),
          if (long)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(_expanded ? 'Show less' : 'Show more'),
              ),
            ),
          if (post.images.isNotEmpty || post.video != null) ...[
            const SizedBox(height: 8),
            PostMedia(images: post.images, video: post.video),
          ],
          const SizedBox(height: 8),
          _ReviewButtons(onAction: widget.onAction),
        ],
      ),
    );
  }
}

// ── Communities ─────────────────────────────────────────────────────────────

class _CommunitiesQueue extends ConsumerWidget {
  const _CommunitiesQueue();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PagedListView<Community>(
      provider: pendingCommunitiesProvider,
      emptyIcon: Icons.task_alt,
      emptyMessage: tr('No communities waiting for review.'),
      itemBuilder: (context, c) => _PendingCommunityCard(
        key: ValueKey(c.id),
        community: c,
        onAction: (action) => _review(
          context,
          what: 'community',
          action: action,
          send: (reason) =>
              ref.read(pendingCommunitiesProvider.notifier).review(c.id, action, reason: reason),
        ),
      ),
    );
  }
}

class _PendingCommunityCard extends StatelessWidget {
  const _PendingCommunityCard({super.key, required this.community, required this.onAction});

  final Community community;
  final void Function(ReviewAction action) onAction;

  @override
  Widget build(BuildContext context) {
    final c = community;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    const violet = Color(0xFF7C3AED);

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NetworkImageBox(
                path: c.image,
                width: 56,
                height: 56,
                borderRadius: BorderRadius.circular(12),
                fallbackIcon: Icons.groups_outlined,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    Text(
                      [
                        if (c.createdByName != null) 'by ${c.createdByName}',
                        if (c.createdAt != null) timeAgo(c.createdAt!),
                      ].join(' · '),
                      style: muted,
                    ),
                    Text(
                      [c.visibilityLabel, ?c.categoryName, ?c.country].join(' · '),
                      style: muted,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (c.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(c.description, maxLines: 6, overflow: TextOverflow.ellipsis),
          ],
          if (c.rules.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(tr('${c.rules.length} community ${c.rules.length == 1 ? 'rule' : 'rules'}'), style: muted),
          ],
          const SizedBox(height: 10),
          if (c.needsInfo)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: violet.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                tr('Waiting for the creator to update it'
                '${(c.rejectionReason ?? '').isEmpty ? '.' : ': ${c.rejectionReason}'}'),
                style: const TextStyle(color: violet),
              ),
            )
          else
            _ReviewButtons(onAction: onAction),
        ],
      ),
    );
  }
}

// ── Business / Jobs / Events ────────────────────────────────────────────────

class _ListingQueue extends ConsumerWidget {
  const _ListingQueue({required this.kind});

  final ListingKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = pendingListingsProvider(kind);
    return PagedListView<Listing>(
      provider: provider,
      emptyIcon: Icons.task_alt,
      emptyMessage: tr('No ${kind.label.toLowerCase()} waiting for review.'),
      itemBuilder: (context, item) => Column(
        key: ValueKey(item.id),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListingCard(
            listing: item,
            onTap: () => context.push(AppRoutes.listingDetail(kind, item.id, admin: true)),
          ),
          const SizedBox(height: 6),
          _ReviewButtons(
            onAction: (action) => _review(
              context,
              what: kind.singular,
              action: action,
              rejectReasonRequired: kind == ListingKind.events,
              rejectWarning: kind == ListingKind.events
                  ? 'The organiser is notified with your reason.'
                  : 'This permanently deletes the ${kind.singular}. The owner is notified.',
              send: (reason) => ref.read(provider.notifier).review(item.id, action, reason: reason),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Students / Mentors ──────────────────────────────────────────────────────

class _StudentQueue extends ConsumerWidget {
  const _StudentQueue({required this.mentors});

  final bool mentors;

  Future<void> _act(BuildContext context, WidgetRef ref, StudentQueueItem s, bool approve) async {
    String? reason;
    if (approve) {
      final ok = await confirmAction(
        context,
        title: mentors ? 'Approve ${s.name} as a mentor?' : 'Verify ${s.name}?',
        message: mentors
            ? 'They get the Verified Mentor badge and appear in mentor searches.'
            : 'Their student profile becomes verified.',
        confirmLabel: tr('Approve'),
      );
      if (!ok) return;
    } else {
      reason = await showReasonDialog(
        context,
        title: mentors ? 'Reject mentor application' : 'Request more information',
        message: mentors ? 'The student is notified with your reason.' : 'Tell the student what to fix.',
        confirmLabel: mentors ? 'Reject' : 'Send',
        mustProvide: true,
        destructive: mentors,
      );
      if (reason == null) return;
    }
    if (!context.mounted) return;
    try {
      await ref.read(studentQueueProvider(mentors).notifier).review(s, approve: approve, reason: reason);
      if (context.mounted) context.showSnack(approve ? 'Approved' : 'Sent to the student');
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _viewDocument(BuildContext context, WidgetRef ref, StudentQueueItem s) async {
    if (!s.documentIsImage) {
      context.showSnack(tr('PDF documents can be viewed on the web admin console.'));
      return;
    }
    try {
      final bytes = await ref.read(approvalRepositoryProvider).verificationDocument(s.userId);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: InteractiveViewer(child: Image.memory(bytes))),
              TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Close'))),
            ],
          ),
        ),
      );
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return PagedListView<StudentQueueItem>(
      provider: studentQueueProvider(mentors),
      emptyIcon: Icons.task_alt,
      emptyMessage: mentors ? 'No mentor applications waiting.' : 'No students waiting for verification.',
      itemBuilder: (context, s) => _Card(
        key: ValueKey(s.userId),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              AppAvatar(name: s.name, imagePath: s.avatar, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.name, style: theme.textTheme.titleSmall),
                  Text([?s.email, if (s.createdAt != null) timeAgo(s.createdAt!)].join(' · '), style: muted),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            Text([?s.course, ?s.studyLevel, ?s.yearOfStudy].join(' · ')),
            Text([?s.university, ?s.city, ?s.country].join(', '), style: muted),
            if (s.languages.isNotEmpty) Text(tr('Languages: ${s.languages.join(', ')}'), style: muted),
            if (s.shortIntro != null) ...[const SizedBox(height: 6), Text(s.shortIntro!)],
            if (mentors && s.mentorBio != null) ...[const SizedBox(height: 6), Text(tr('Mentor bio: ${s.mentorBio}'))],
            if (mentors && s.guidanceAreas.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, children: [
                for (final a in s.guidanceAreas) SmallBadge(a.replaceAll('_', ' ')),
              ]),
            ],
            if (s.documentName != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _viewDocument(context, ref, s),
                  icon: Icon(s.documentIsImage ? Icons.image_outlined : Icons.picture_as_pdf_outlined),
                  label: Text(s.documentName!, overflow: TextOverflow.ellipsis),
                ),
              ),
            const SizedBox(height: 8),
            if (s.needsInfo)
              Text(
                tr('Waiting for the student to update their profile${s.reason == null ? '.' : ': ${s.reason}'}'),
                style: const TextStyle(color: Color(0xFF7C3AED)),
              )
            else
              Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                  onPressed: () => _act(context, ref, s, false),
                  child: Text(mentors ? 'Reject' : 'More info'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                  onPressed: () => _act(context, ref, s, true),
                  child: Text(tr('Approve')),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}
