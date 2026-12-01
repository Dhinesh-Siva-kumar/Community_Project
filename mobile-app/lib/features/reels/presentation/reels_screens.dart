import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../domain/reel.dart';
import 'reels_providers.dart';
import 'widgets/reel_grid.dart';
import 'widgets/reel_page.dart';
import 'widgets/reel_sheets.dart';
import 'widgets/reel_upload_banner.dart';

/// The Reels tab: a full-screen vertical feed with For you / Trending /
/// Latest on top. The shell hides its app bar on this tab.
///
/// [basePath] is where this screen's own links (create, explore) and the
/// reels it shows (hashtag chips, owner-edit) navigate under — `/reels`
/// normally, or `/admin/reels/watch` when the admin console reuses this
/// screen (see AppRoutes.adminReelsWatch / app_router.dart).
class ReelsScreen extends ConsumerWidget {
  const ReelsScreen({super.key, this.basePath = AppRoutes.reels});

  final String basePath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(reelConfigProvider);
    final tab = ref.watch(reelTabProvider);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: Colors.black,
        child: config.when(
          loading: () => const _DarkLoading(),
          error: (e, _) => _DarkMessage(
            icon: Icons.wifi_off_rounded,
            text: e is ApiException ? e.message : tr("Couldn't load reels."),
            onRetry: () => ref.invalidate(reelConfigProvider),
          ),
          data: (c) => !c.enabled
              ? _DarkMessage(icon: Icons.movie_filter_outlined, text: tr("Reels aren't available yet."))
              : Stack(
                  children: [
                    // Keyed by tab so each tab keeps its own position.
                    _ReelPager(
                      key: ValueKey(tab),
                      provider: reelFeedProvider(tab),
                      emptyText: tr('No reels here yet.'),
                      basePath: basePath,
                    ),
                    SafeArea(child: _FeedTopBar(tab: tab, basePath: basePath)),
                    const SafeArea(child: Padding(padding: EdgeInsets.only(top: 52), child: ReelUploadBanner())),
                  ],
                ),
        ),
      ),
    );
  }
}

class _FeedTopBar extends ConsumerWidget {
  const _FeedTopBar({required this.tab, required this.basePath});

  final ReelFeedTab tab;
  final String basePath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final t in ReelFeedTab.values)
                    _TopTab(
                      label: tr(t.label),
                      selected: t == tab,
                      onTap: () {
                        // Re-tapping the current tab reloads it.
                        if (t == tab) {
                          ref.read(reelFeedProvider(t).notifier).refresh();
                        } else {
                          ref.read(reelTabProvider.notifier).select(t);
                        }
                      },
                    ),
                ],
              ),
            ),
          ),
          if (ref.watch(reelConfigProvider).value?.uploadsEnabled ?? false)
            IconButton(
              tooltip: tr('Create a reel'),
              color: Colors.white,
              icon: const Icon(Icons.add_box_outlined, shadows: [Shadow(color: Colors.black54, blurRadius: 6)]),
              onPressed: () => context.push(AppRoutes.reelCreateFrom(basePath)),
            ),
          IconButton(
            tooltip: tr('Explore reels'),
            color: Colors.white,
            icon: const Icon(Icons.search, shadows: [Shadow(color: Colors.black54, blurRadius: 6)]),
            onPressed: () => context.push(AppRoutes.reelsExploreFrom(basePath)),
          ),
        ],
      ),
    );
  }
}

class _TopTab extends StatelessWidget {
  const _TopTab({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white70,
                  fontSize: 16,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 3,
                width: selected ? 22 : 0,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A vertical, snap-to-page list of reels from any [ReelListController].
class _ReelPager extends ConsumerStatefulWidget {
  const _ReelPager({
    super.key,
    required this.provider,
    required this.emptyText,
    this.initialIndex = 0,
    this.basePath = AppRoutes.reels,
  });

  final AsyncNotifierProvider<ReelListController, ReelListState> provider;
  final String emptyText;
  final int initialIndex;
  final String basePath;

  @override
  ConsumerState<_ReelPager> createState() => _ReelPagerState();
}

class _ReelPagerState extends ConsumerState<_ReelPager> {
  late final PageController _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _onPage(int i, ReelListState state) {
    setState(() => _index = i);
    // Fetch more a few reels before the end.
    if (i >= state.items.length - 3) ref.read(widget.provider.notifier).loadMore();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(widget.provider);
    final controller = ref.read(widget.provider.notifier);
    return async.when(
      skipLoadingOnRefresh: true,
      loading: () => const _DarkLoading(),
      error: (e, _) => _DarkMessage(
        icon: Icons.wifi_off_rounded,
        text: e is ApiException ? e.message : tr("Couldn't load reels."),
        onRetry: () => ref.invalidate(widget.provider),
      ),
      data: (state) {
        if (state.items.isEmpty) {
          return _DarkMessage(icon: Icons.movie_filter_outlined, text: widget.emptyText, onRetry: controller.refresh);
        }
        final count = state.items.length + (state.hasMore || state.loadMoreError != null ? 1 : 0);
        // Also swipe with a mouse / trackpad (Flutter ignores mouse drags by
        // default) — tablets with a mouse, and the web build used in dev.
        return ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
          child: PageView.builder(
          controller: _pages,
          scrollDirection: Axis.vertical,
          // Builds the next page off-screen too, so its video can preload.
          allowImplicitScrolling: true,
          itemCount: count,
          onPageChanged: (i) => _onPage(i, state),
          itemBuilder: (context, i) {
            if (i >= state.items.length) {
              return state.loadMoreError != null
                  ? _DarkMessage(icon: Icons.wifi_off_rounded, text: state.loadMoreError!, onRetry: controller.loadMore)
                  : const _DarkLoading();
            }
            final reel = state.items[i];
            return ReelPage(
              key: ValueKey(reel.id),
              reel: reel,
              active: i == _index,
              preload: i == _index + 1,
              bottomInset: MediaQuery.paddingOf(context).bottom,
              actions: reelActionsFor(context, ref, controller, reel, basePath: widget.basePath),
            );
          },
          ),
        );
      },
    );
  }
}

/// Full-screen player for a list opened from a grid (explore, profile) or
/// for one reel opened by id (`/reels/:id` — notifications, share links).
class ReelViewerScreen extends ConsumerWidget {
  const ReelViewerScreen({super.key, required this.reelId, this.args, this.basePath = AppRoutes.reels});

  final String reelId;
  final ReelViewerArgs? args;
  final String basePath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = ReelViewerSource(reelId, reels: args?.reels);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            _ReelPager(
              provider: reelViewerProvider(source),
              emptyText: tr('This reel is no longer available.'),
              initialIndex: args?.index ?? 0,
              basePath: basePath,
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  color: Colors.white,
                  icon: const Icon(Icons.arrow_back, shadows: [Shadow(color: Colors.black54, blurRadius: 6)]),
                  onPressed: () => context.canPop() ? context.pop() : context.go(basePath),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Route `extra` for [ReelViewerScreen]: the list to swipe through and where to start.
class ReelViewerArgs {
  const ReelViewerArgs(this.reels, this.index);

  final List<Reel> reels;
  final int index;
}

void openReelViewer(BuildContext context, List<Reel> reels, int index, {String basePath = AppRoutes.reels}) {
  // Only reels with a playable video go into the swipe list.
  final playable = [for (final r in reels) if (r.videoUrl != null) r];
  final start = playable.indexWhere((r) => r.id == reels[index].id);
  if (start < 0) return;
  context.push(AppRoutes.reelDetailFrom(basePath, reels[index].id), extra: ReelViewerArgs(playable, start));
}

// ── Explore / search ──────────────────────────────────────────────────────

class ReelsExploreScreen extends ConsumerStatefulWidget {
  const ReelsExploreScreen({super.key, this.initialHashtag, this.basePath = AppRoutes.reels});

  final String? initialHashtag;
  final String basePath;

  @override
  ConsumerState<ReelsExploreScreen> createState() => _ReelsExploreScreenState();
}

class _ReelsExploreScreenState extends ConsumerState<ReelsExploreScreen> {
  late final _search = TextEditingController(text: widget.initialHashtag == null ? '' : '#${widget.initialHashtag}');
  late ReelQuery _query = _parse(_search.text, null);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// `#tag` searches a hashtag; anything else searches captions and members.
  static ReelQuery _parse(String text, int? categoryId) {
    final t = text.trim();
    if (t.startsWith('#') && t.length > 1) {
      return ReelQuery(hashtag: t.substring(1).split(RegExp(r'\s')).first.toLowerCase(), categoryId: categoryId);
    }
    return ReelQuery(text: t.isEmpty ? null : t, categoryId: categoryId);
  }

  void _submit() => setState(() => _query = _parse(_search.text, _query.categoryId));

  void _setCategory(int? id) => setState(() => _query = _parse(_search.text, id == _query.categoryId ? null : id));

  void _pickHashtag(String tag) {
    _search.text = '#$tag';
    _submit();
  }

  void _clear() {
    _search.clear();
    setState(() => _query = const ReelQuery());
  }

  @override
  Widget build(BuildContext context) {
    final explore = ref.watch(reelExploreProvider);
    final categories = explore.value?.categories ?? const <ReelCategory>[];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: tr('Search reels or #hashtags'),
            border: InputBorder.none,
            suffixIcon: _search.text.isEmpty && _query.isEmpty
                ? null
                : IconButton(tooltip: tr('Clear'), icon: const Icon(Icons.close), onPressed: _clear),
          ),
          onChanged: (_) => setState(() {}),
        ),
        actions: [IconButton(tooltip: tr('Search'), icon: const Icon(Icons.search), onPressed: _submit)],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ReelUploadBanner(),
          if (categories.isNotEmpty)
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                children: [
                  for (final c in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(c.name),
                        selected: _query.categoryId == c.id,
                        onSelected: (_) => _setCategory(c.id),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: _query.isEmpty
                ? _ExploreHome(explore: explore, onHashtag: _pickHashtag, basePath: widget.basePath)
                : _SearchResults(query: _query, basePath: widget.basePath),
          ),
        ],
      ),
    );
  }
}

class _ExploreHome extends ConsumerWidget {
  const _ExploreHome({required this.explore, required this.onHashtag, required this.basePath});

  final AsyncValue<ReelExplore> explore;
  final ValueChanged<String> onHashtag;
  final String basePath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return explore.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _LightMessage(
        text: e is ApiException ? e.message : tr("Couldn't load reels."),
        onRetry: () => ref.invalidate(reelExploreProvider),
      ),
      data: (data) {
        if (data.trending.isEmpty && data.featured.isEmpty) {
          return _LightMessage(text: tr('No reels here yet.'));
        }
        return RefreshIndicator(
          onRefresh: () => ref.refresh(reelExploreProvider.future),
          child: CustomScrollView(
            slivers: [
              if (data.hashtags.isNotEmpty) ...[
                _sectionTitle(theme, tr('Trending hashtags')),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final h in data.hashtags)
                          ActionChip(label: Text('#${h.tag}  ${compactCount(h.reelCount)}'), onPressed: () => onHashtag(h.tag)),
                      ],
                    ),
                  ),
                ),
              ],
              if (data.featured.isNotEmpty) ...[
                _sectionTitle(theme, tr('Featured')),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 220,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: data.featured.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) => SizedBox(
                        width: 124,
                        child: ReelGridTile(reel: data.featured[i], onTap: () => openReelViewer(context, data.featured, i, basePath: basePath)),
                      ),
                    ),
                  ),
                ),
              ],
              if (data.trending.isNotEmpty) ...[
                _sectionTitle(theme, tr('Trending')),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  sliver: SliverGrid(
                    gridDelegate: reelGridDelegate,
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => ReelGridTile(reel: data.trending[i], onTap: () => openReelViewer(context, data.trending, i, basePath: basePath)),
                      childCount: data.trending.length,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  static Widget _sectionTitle(ThemeData theme, String text) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(text, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ),
      );
}

class _SearchResults extends ConsumerWidget {
  const _SearchResults({required this.query, required this.basePath});

  final ReelQuery query;
  final String basePath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ReelGrid(
      provider: reelSearchProvider(query),
      emptyText: query.hashtag != null ? tr('No reels with this hashtag yet.') : tr('No reels match your search.'),
      basePath: basePath,
    );
  }
}

// ── My reels / Saved ──────────────────────────────────────────────────────

/// Profile ▸ My reels: the member's own reels (with their status) and the
/// reels they saved.
class MyReelsScreen extends ConsumerWidget {
  const MyReelsScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canCreate = ref.watch(reelConfigProvider).value?.uploadsEnabled ?? false;
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('My reels')),
          bottom: TabBar(tabs: [Tab(text: tr('My reels')), Tab(text: tr('Saved'))]),
        ),
        floatingActionButton: canCreate
            ? FloatingActionButton.extended(
                onPressed: () => context.push(AppRoutes.reelCreate),
                icon: const Icon(Icons.add),
                label: Text(tr('New reel')),
              )
            : null,
        body: Column(
          children: [
            const ReelUploadBanner(),
            Expanded(
              child: TabBarView(
                children: [
                  ReelGrid(
                    provider: myReelsProvider(MyReelsList.mine),
                    emptyText: tr("You haven't posted any reels yet. Tap New reel to create one."),
                    showStatus: true,
                    // Drafts, failures and rejections open the editor instead of the player.
                    onOpen: (context, reels, i) => reels[i].isLive || reels[i].status == ReelStatus.pending
                        ? openReelViewer(context, reels, i)
                        : context.push(AppRoutes.reelEdit(reels[i].id)),
                  ),
                  ReelGrid(provider: myReelsProvider(MyReelsList.saved), emptyText: tr('Reels you save appear here.')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Shared states ─────────────────────────────────────────────────────────

class _DarkLoading extends StatelessWidget {
  const _DarkLoading();

  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator(color: Colors.white70));
}

class _DarkMessage extends StatelessWidget {
  const _DarkMessage({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: Colors.white60),
              const SizedBox(height: 12),
              Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15)),
              if (onRetry != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                  icon: const Icon(Icons.refresh),
                  label: Text(tr('Retry')),
                ),
              ],
            ],
          ),
        ),
      );
}

class _LightMessage extends StatelessWidget {
  const _LightMessage({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text, textAlign: TextAlign.center),
              if (onRetry != null) TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(tr('Retry'))),
            ],
          ),
        ),
      );
}
