import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/widgets/network_image_box.dart';
import '../../domain/reel.dart';
import '../reels_providers.dart';
import '../reels_screens.dart';
import 'reel_page.dart';

/// 9:16 tiles, 3 per row on phones (more on wider screens).
const reelGridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 160,
  childAspectRatio: 9 / 16,
  mainAxisSpacing: 4,
  crossAxisSpacing: 4,
);

/// A paged grid of reels from any [ReelListController]; tapping a tile
/// opens the full-screen viewer on that list.
class ReelGrid extends ConsumerWidget {
  const ReelGrid({
    super.key,
    required this.provider,
    required this.emptyText,
    this.showStatus = false,
    this.onOpen,
    this.basePath = AppRoutes.reels,
  });

  final AsyncNotifierProvider<ReelListController, ReelListState> provider;
  final String emptyText;

  /// Show each reel's moderation status (the member's own reels).
  final bool showStatus;

  /// Overrides what tapping a tile does (default: the full-screen viewer,
  /// opened under [basePath]).
  final void Function(BuildContext context, List<Reel> reels, int index)? onOpen;

  final String basePath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    return async.when(
      skipLoadingOnRefresh: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _Message(
        icon: Icons.wifi_off_rounded,
        text: e is ApiException ? e.message : tr("Couldn't load reels."),
        onRetry: () => ref.invalidate(provider),
      ),
      data: (state) => RefreshIndicator(
        onRefresh: controller.refresh,
        child: state.items.isEmpty
            ? ListView(children: [const SizedBox(height: 80), _Message(icon: Icons.movie_filter_outlined, text: emptyText)])
            : NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.extentAfter < 400) controller.loadMore();
                  return false;
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.all(4),
                      sliver: SliverGrid(
                        gridDelegate: reelGridDelegate,
                        delegate: SliverChildBuilderDelegate(
                          (context, i) => ReelGridTile(
                            reel: state.items[i],
                            showStatus: showStatus,
                            // Own unfinished reels have no video yet but can still be opened.
                            alwaysTappable: onOpen != null,
                            onTap: () => onOpen != null
                                ? onOpen!(context, state.items, i)
                                : openReelViewer(context, state.items, i, basePath: basePath),
                          ),
                          childCount: state.items.length,
                        ),
                      ),
                    ),
                    if (state.loadingMore)
                      const SliverToBoxAdapter(
                        child: Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
                      )
                    else if (state.loadMoreError != null)
                      SliverToBoxAdapter(
                        child: Center(
                          child: TextButton.icon(
                            onPressed: controller.loadMore,
                            icon: const Icon(Icons.refresh),
                            label: Text(tr('Load more')),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// A cover tile with the view count, length and (optionally) status.
class ReelGridTile extends StatelessWidget {
  const ReelGridTile({super.key, required this.reel, required this.onTap, this.showStatus = false, this.alwaysTappable = false});

  final Reel reel;
  final VoidCallback onTap;
  final bool showStatus, alwaysTappable;

  static const _shadow = [Shadow(color: Colors.black87, blurRadius: 4)];

  @override
  Widget build(BuildContext context) {
    final playable = reel.videoUrl != null || alwaysTappable;
    final seconds = reel.durationMs == null ? null : (reel.durationMs! / 1000).round();
    final label = reel.caption.trim().isEmpty ? tr('Reel by {name}').replaceAll('{name}', reel.user.name) : reel.caption.trim();
    return Semantics(
      button: playable,
      label: label,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Material(
          color: Colors.black,
          child: InkWell(
            onTap: playable ? onTap : null,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (reel.coverUrl != null)
                  NetworkImageBox(path: reel.coverUrl, fallbackIcon: Icons.movie_outlined)
                else
                  const Center(child: Icon(Icons.movie_outlined, color: Colors.white38, size: 32)),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0x99000000)],
                      stops: [0.6, 1],
                    ),
                  ),
                ),
                if (showStatus && !(reel.status == ReelStatus.approved && reel.isPublic))
                  Positioned(top: 6, left: 6, right: 6, child: Align(alignment: Alignment.topLeft, child: _StatusBadge(reel: reel))),
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: Row(
                    children: [
                      const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 16, shadows: _shadow),
                      Text(
                        compactCount(reel.views),
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, shadows: _shadow),
                      ),
                    ],
                  ),
                ),
                if (seconds != null)
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: Text(
                      '${seconds}s',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, shadows: _shadow),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.reel});

  final Reel reel;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (reel.status) {
      ReelStatus.pending || ReelStatus.processing => (const Color(0xFFFBBF24), Colors.black),
      ReelStatus.approved || ReelStatus.draft => (Colors.black54, Colors.white),
      _ => (const Color(0xFFDC2626), Colors.white),
    };
    final text = reel.status == ReelStatus.approved ? tr('Private') : reel.status.label;
    return DecoratedBox(
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        child: Text(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: fg, fontSize: 10.5, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: muted),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: muted)),
            if (onRetry != null)
              TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(tr('Retry'))),
          ],
        ),
      ),
    );
  }
}
