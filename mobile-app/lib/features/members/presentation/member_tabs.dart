import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/launcher.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/network_image_box.dart';
import '../../feed/data/repositories/feed_repository_impl.dart';
import '../../feed/domain/entities/post.dart';
import '../../listings/data/listings_repository_impl.dart';
import '../../listings/domain/listing.dart';
import '../../listings/domain/listings_repository.dart';
import '../../listings/presentation/widgets/listing_cards.dart';
import '../../profile/data/profile_repository_impl.dart';
import '../../reels/presentation/reels_providers.dart';
import '../../reels/presentation/widgets/reel_grid.dart';
import '../data/members_repository.dart';

/// Tabs on a member's profile, same set as the web `/profile/:userId` page
/// (Media grid, Reels, Posts, Activity, Communities, About).
enum MemberTab {
  media('Photos', Icons.grid_on_rounded),
  reels('Reels', Icons.movie_outlined),
  posts('Posts', Icons.article_outlined),
  activity('Activity', Icons.timeline_rounded),
  communities('Communities', Icons.groups_2_outlined),
  about('About', Icons.info_outline),
  // Management tabs: only on your own profile, never shown to other members.
  businesses('Businesses', Icons.storefront_outlined, selfOnly: true),
  jobs('Jobs', Icons.work_outline, selfOnly: true),
  events('Events', Icons.event_outlined, selfOnly: true),
  saved('Saved', Icons.bookmark_border, selfOnly: true);

  const MemberTab(this.label, this.icon, {this.selfOnly = false});
  final String label;
  final IconData icon;
  final bool selfOnly;

  /// The tabs to show: everything for your own profile, the public set otherwise.
  static List<MemberTab> forViewer({required bool isSelf}) => [
    for (final t in values)
      if (isSelf || !t.selfOnly) t,
  ];
}

/// Items fetched per "Load more" press on the profile lists.
const _pageSize = 20;

typedef _ListingKey = ({ListingKind kind, ListingScope scope});

/// First page of the signed-in member's own (or saved) jobs / businesses / events.
final ownListingsProvider = FutureProvider.autoDispose
    .family<List<Listing>, _ListingKey>(
      (ref, k) async =>
          (await ref
                  .watch(listingsRepositoryProvider)
                  .list(k.kind, ListingQuery(scope: k.scope)))
              .items,
    );

final savedPostsPreviewProvider = FutureProvider.autoDispose<List<Post>>(
  (ref) async =>
      (await ref.watch(profileRepositoryProvider).savedPosts(page: 1)).items,
);

/// The body of one [MemberTab].
class MemberTabBody extends ConsumerWidget {
  const MemberTabBody({super.key, required this.tab, required this.member});

  final MemberTab tab;
  final Member member;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (tab) {
    MemberTab.media => _MediaGrid(userId: member.id),
    MemberTab.reels => ReelGrid(
      provider: reelSearchProvider(ReelQuery(userId: member.id)),
      emptyText: tr('No reels yet.'),
    ),
    MemberTab.posts => _PostsList(userId: member.id),
    MemberTab.activity => _ActivityList(userId: member.id),
    MemberTab.communities => _CommunitiesList(userId: member.id),
    MemberTab.about => _About(member: member),
    MemberTab.businesses => const _OwnListings(
      kind: ListingKind.business,
      scope: ListingScope.mine,
    ),
    MemberTab.jobs => const _OwnListings(
      kind: ListingKind.jobs,
      scope: ListingScope.mine,
    ),
    MemberTab.events => const _OwnListings(
      kind: ListingKind.events,
      scope: ListingScope.mine,
    ),
    MemberTab.saved => const _SavedTab(),
  };
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}

/// A list that loads one page at a time with a "Load more" button (profile tabs sit
/// inside a scroll view, so they can't paginate on scroll).
class _Pager<T> extends StatefulWidget {
  const _Pager({required this.fetch, required this.builder, required this.empty});

  /// Page numbers start at 1.
  final Future<({List<T> items, bool hasMore})> Function(int page) fetch;
  final Widget Function(List<T> items) builder;
  final String empty;

  @override
  State<_Pager<T>> createState() => _PagerState<T>();
}

class _PagerState<T> extends State<_Pager<T>> {
  final _items = <T>[];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.fetch(_page + 1);
      if (!mounted) return;
      setState(() {
        _page++;
        _items.addAll(r.items);
        _hasMore = r.hasMore && r.items.isNotEmpty;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      if (_loading) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
      if (_error != null) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Text(_error!, textAlign: TextAlign.center),
            TextButton(onPressed: _load, child: Text(tr('Retry'))),
          ]),
        );
      }
      return _Empty(widget.empty);
    }
    return Column(children: [
      widget.builder(_items),
      if (_loading)
        const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())
      else if (_error != null)
        TextButton(onPressed: _load, child: Text('$_error  ·  ${tr('Retry')}'))
      else if (_hasMore)
        TextButton(onPressed: _load, child: Text(tr('Load more'))),
      const SizedBox(height: 12),
    ]);
  }
}

class _MediaGrid extends ConsumerWidget {
  const _MediaGrid({required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Pager<Post>(
        empty: tr('No photos or videos yet.'),
        fetch: (page) async {
          final posts = await ref
              .read(feedRepositoryProvider)
              .getMemberPosts(userId, mediaOnly: true, page: page, limit: _pageSize);
          return (items: posts, hasMore: posts.length >= _pageSize);
        },
        builder: (posts) => GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(2),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
          ),
          itemCount: posts.length,
          itemBuilder: (_, i) {
            final p = posts[i];
            final hasImage = p.images.isNotEmpty;
            return InkWell(
              onTap: () => context.push(AppRoutes.postDetail(p.id)),
              child: Stack(fit: StackFit.expand, children: [
                if (hasImage)
                  NetworkImageBox(path: p.images.first)
                else
                  ColoredBox(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: const Icon(Icons.play_circle_outline, size: 36),
                  ),
                if (p.images.length > 1)
                  const Positioned(top: 6, right: 6, child: Icon(Icons.collections, size: 16, color: Colors.white)),
                if (p.video != null && hasImage)
                  const Positioned(top: 6, right: 6, child: Icon(Icons.videocam, size: 18, color: Colors.white)),
              ]),
            );
          },
        ),
      );
}

class _PostsList extends ConsumerWidget {
  const _PostsList({required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Pager<Post>(
        empty: tr('No posts yet.'),
        fetch: (page) async {
          final posts = await ref
              .read(feedRepositoryProvider)
              .getMemberPosts(userId, page: page, limit: _pageSize);
          return (items: posts, hasMore: posts.length >= _pageSize);
        },
        builder: (posts) => Column(children: [
          for (final p in posts)
            ListTile(
              onTap: () => context.push(AppRoutes.postDetail(p.id)),
              title: Text(p.content, maxLines: 3, overflow: TextOverflow.ellipsis),
              subtitle: Text([p.communityName, if (p.createdAt != null) timeAgo(p.createdAt!)].join(' · ')),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.favorite_border, size: 16),
                const SizedBox(width: 2),
                Text('${p.likeCount}'),
                const SizedBox(width: 10),
                const Icon(Icons.chat_bubble_outline, size: 16),
                const SizedBox(width: 2),
                Text('${p.commentCount}'),
              ]),
            ),
        ]),
      );
}

class _ActivityList extends ConsumerWidget {
  const _ActivityList({required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Pager<MemberActivity>(
        empty: tr('No recent activity.'),
        fetch: (page) => ref.read(membersRepositoryProvider).activity(userId, page: page, limit: _pageSize),
        builder: (items) => Column(children: [
          for (final a in items)
            ListTile(
              leading: Icon(switch (a.type) {
                'POST' => Icons.article_outlined,
                'COMMENT' => Icons.chat_bubble_outline,
                _ => Icons.group_add_outlined,
              }),
              title: Text(switch (a.type) {
                'POST' => tr('Posted in ${a.communityName ?? ''}'),
                'COMMENT' => tr('Commented in ${a.communityName ?? ''}'),
                _ => tr('Joined ${a.communityName ?? ''}'),
              }),
              subtitle: Text(
                [if (a.text.isNotEmpty) a.text, if (a.createdAt != null) timeAgo(a.createdAt!)].join('\n'),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              isThreeLine: a.text.isNotEmpty,
              onTap: a.postId != null
                  ? () => context.push(AppRoutes.postDetail(a.postId!))
                  : a.communityId != null
                      ? () => context.push(AppRoutes.communityDetail(a.communityId!))
                      : null,
            ),
        ]),
      );
}

class _CommunitiesList extends ConsumerWidget {
  const _CommunitiesList({required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Pager<MemberCommunity>(
        empty: tr('Not in any community yet.'),
        fetch: (page) async {
          final items = await ref.read(membersRepositoryProvider).communities(userId, page: page, limit: _pageSize);
          return (items: items, hasMore: items.length >= _pageSize);
        },
        builder: (items) => Column(children: [
          for (final c in items)
            ListTile(
              leading: AppAvatar(name: c.name, imagePath: c.image, size: 40),
              title: Text(c.name),
              subtitle: c.description == null ? null : Text(c.description!, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: c.isPrivate ? const Icon(Icons.lock_outline, size: 18) : null,
              onTap: () => context.push(AppRoutes.communityDetail(c.id)),
            ),
        ]),
      );
}

class _About extends StatelessWidget {
  const _About({required this.member});
  final Member member;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = member;
    final rows = <(IconData, String, String?, Uri?)>[
      (Icons.work_outline, 'Company', m.company, null),
      (Icons.school_outlined, 'Institution', m.institution, null),
      (Icons.menu_book_outlined, 'Course', m.course, null),
      (Icons.link, 'Website', m.website, _uri(m.website)),
      (
        Icons.business_center_outlined,
        'LinkedIn',
        m.linkedinUrl,
        _uri(m.linkedinUrl),
      ),
    ];
    if (!m.hasAbout) return _Empty(tr('Nothing to show yet.'));
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (m.bio != null) ...[
            Text(m.bio!, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
          ],
          for (final (icon, label, value, uri) in rows)
            if (value != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      icon,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 96,
                      child: Text(
                        tr(label),
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                    Expanded(
                      child: uri == null
                          ? Text(value)
                          : InkWell(
                              onTap: () => openExternal(context, uri),
                              child: Text(
                                value,
                                style: TextStyle(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
          if (m.interests.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(tr('Interests'), style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [for (final i in m.interests) Chip(label: Text(i))],
            ),
          ],
        ],
      ),
    );
  }

  /// Only http(s) links are tappable (a profile field is user-supplied text).
  static Uri? _uri(String? raw) {
    if (raw == null) return null;
    final u = Uri.tryParse(raw.contains('://') ? raw : 'https://$raw');
    return u != null &&
            (u.scheme == 'http' || u.scheme == 'https') &&
            u.host.isNotEmpty
        ? u
        : null;
  }
}

/// Your own listings (any moderation status) or your saved ones, as cards that open the detail page.
class _OwnListings extends ConsumerWidget {
  const _OwnListings({required this.kind, required this.scope});

  final ListingKind kind;
  final ListingScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (kind: kind, scope: scope);
    return AsyncSection<List<Listing>>(
      value: ref.watch(ownListingsProvider(key)),
      onRetry: () => ref.invalidate(ownListingsProvider(key)),
      data: (items) {
        if (items.isEmpty) {
          return _Empty(
            scope == ListingScope.mine
                ? tr('You have not posted any ${kind.label.toLowerCase()} yet.')
                : tr('Nothing saved here yet.'),
          );
        }
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              for (final l in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ListingCard(
                    listing: l,
                    showStatus: scope == ListingScope.mine,
                    onTap: () =>
                        context.push(AppRoutes.listingDetail(kind, l.id)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Saved posts, jobs, businesses and events behind one set of chips (web: Saved tab filter).
class _SavedTab extends ConsumerStatefulWidget {
  const _SavedTab();

  @override
  ConsumerState<_SavedTab> createState() => _SavedTabState();
}

class _SavedTabState extends ConsumerState<_SavedTab> {
  // null = saved posts, otherwise the listing kind.
  ListingKind? _kind;

  @override
  Widget build(BuildContext context) {
    final chips = <(String, ListingKind?)>[
      ('Posts', null),
      for (final k in ListingKind.values) (k.label, k),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Wrap(
            spacing: 8,
            children: [
              for (final (label, kind) in chips)
                ChoiceChip(
                  label: Text(tr(label)),
                  selected: _kind == kind,
                  onSelected: (_) => setState(() => _kind = kind),
                ),
            ],
          ),
        ),
        if (_kind == null)
          AsyncSection<List<Post>>(
            value: ref.watch(savedPostsPreviewProvider),
            onRetry: () => ref.invalidate(savedPostsPreviewProvider),
            data: (posts) => posts.isEmpty
                ? _Empty(tr('Posts you save appear here.'))
                : Column(
                    children: [
                      for (final p in posts)
                        ListTile(
                          onTap: () => context.push(AppRoutes.postDetail(p.id)),
                          title: Text(
                            p.content,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(p.communityName),
                        ),
                    ],
                  ),
          )
        else
          _OwnListings(kind: _kind!, scope: ListingScope.saved),
      ],
    );
  }
}
