import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../network/api_exception.dart';
import '../network/json_utils.dart';
import '../utils/extensions.dart';
import 'async_section.dart';

/// A paginated list loaded page by page. Subclasses only fetch a page; this
/// handles first load, refresh, load-more and local edits (remove / replace).
abstract class PagedController<T> extends AsyncNotifier<Paged<T>> {
  bool _loadingMore = false;

  bool get isLoadingMore => _loadingMore;

  /// Fetches page [page] (1-based). Throws `ApiException`.
  Future<Paged<T>> fetchPage(int page);

  @override
  Future<Paged<T>> build() => fetchPage(1);

  /// Reloads from page 1, keeping current items visible until it lands.
  Future<void> refresh() async {
    final next = await AsyncValue.guard(() => fetchPage(1));
    if (ref.mounted) state = next;
  }

  /// Appends the next page. Throws `ApiException` (current items stay).
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || _loadingMore) return;
    _loadingMore = true;
    try {
      final next = await fetchPage(current.page + 1);
      if (!ref.mounted) return;
      final latest = state.value ?? current;
      state = AsyncData(Paged(
        items: [...latest.items, ...next.items],
        page: next.page,
        totalPages: next.totalPages,
        total: next.total,
      ));
    } finally {
      _loadingMore = false;
    }
  }

  /// Applies a local change to the loaded items (optimistic updates).
  /// [totalDelta] adjusts the server's total when items are added/removed.
  void updateItems(List<T> Function(List<T> items) update, {int totalDelta = 0}) {
    final current = state.value;
    if (current == null || !ref.mounted) return;
    final total = current.total;
    state = AsyncData(Paged(
      items: update(current.items),
      page: current.page,
      totalPages: current.totalPages,
      total: total == null ? null : math.max(0, total + totalDelta),
    ));
  }
}

/// Scrollable list for a [PagedController]: pull-to-refresh, loads the next
/// page near the end, and shows loading / error / empty states.
class PagedListView<T> extends ConsumerStatefulWidget {
  const PagedListView({
    super.key,
    required this.provider,
    required this.itemBuilder,
    required this.emptyMessage,
    this.emptyIcon = Icons.inbox_outlined,
    this.header,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 88),
    this.separator = 12,
    this.filter,
    this.gridColumns,
  });

  final AsyncNotifierProvider<PagedController<T>, Paged<T>> provider;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final String emptyMessage;
  final IconData emptyIcon;

  /// Shown above the items (e.g. filter chips); scrolls with the list.
  final Widget? header;
  final EdgeInsetsGeometry padding;
  final double separator;

  /// Optional client-side filter over the loaded items.
  final bool Function(T item)? filter;

  /// Lays items out in equal-height rows of this many columns (given the
  /// content width) instead of a single column. Null = plain list.
  final int Function(double width)? gridColumns;

  @override
  ConsumerState<PagedListView<T>> createState() => _PagedListViewState<T>();
}

class _PagedListViewState<T> extends ConsumerState<PagedListView<T>> {
  Future<void> _loadMore() async {
    try {
      await ref.read(widget.provider.notifier).loadMore();
      if (mounted) setState(() {});
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  /// Rows of [PagedListView.gridColumns] tiles; each row is as tall as its
  /// tallest tile, so cards line up whatever the text size.
  Widget _grid(BuildContext context, List<T> items, double width) {
    final columns = widget.gridColumns!(width).clamp(1, 6);
    final gap = widget.separator;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var start = 0; start < items.length; start += columns) ...[
        if (start > 0) SizedBox(height: gap),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var j = 0; j < columns; j++) ...[
              if (j > 0) SizedBox(width: gap),
              Expanded(
                child: start + j < items.length ? widget.itemBuilder(context, items[start + j]) : const SizedBox(),
              ),
            ],
          ]),
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(widget.provider);
    final notifier = ref.read(widget.provider.notifier);

    final List<Widget> body;
    if (value.hasValue) {
      final page = value.requireValue;
      final items = widget.filter == null ? page.items : page.items.where(widget.filter!).toList();
      body = [
        if (items.isEmpty)
          EmptyHint(message: widget.emptyMessage, icon: widget.emptyIcon)
        else if (widget.gridColumns != null)
          LayoutBuilder(builder: (context, constraints) => _grid(context, items, constraints.maxWidth))
        else
          for (final (i, item) in items.indexed) ...[
            if (i > 0) SizedBox(height: widget.separator),
            widget.itemBuilder(context, item),
          ],
        if (page.hasMore)
          _LoadMoreTrigger(
            key: ValueKey('more-${page.page}'),
            loading: notifier.isLoadingMore,
            onVisible: _loadMore,
          ),
      ];
    } else if (value.hasError) {
      body = [
        InlineError(
          message: AsyncSection.errorMessage(value.error),
          onRetry: () => ref.invalidate(widget.provider),
        ),
      ];
    } else {
      body = [for (var i = 0; i < 3; i++) const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: SkeletonBox(height: 110),
      )];
    }

    return RefreshIndicator(
      onRefresh: notifier.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: widget.padding,
        children: [
          if (widget.header != null) ...[widget.header!, const SizedBox(height: 12)],
          ...body,
        ],
      ),
    );
  }
}

/// Fires [onVisible] once when built (i.e. scrolled near), with a manual
/// fallback button.
class _LoadMoreTrigger extends StatefulWidget {
  const _LoadMoreTrigger({super.key, required this.loading, required this.onVisible});

  final bool loading;
  final Future<void> Function() onVisible;

  @override
  State<_LoadMoreTrigger> createState() => _LoadMoreTriggerState();
}

class _LoadMoreTriggerState extends State<_LoadMoreTrigger> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    setState(() => _busy = true);
    await widget.onVisible();
    if (mounted) setState(() => _busy = false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_run()));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: _busy || widget.loading
            ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
            : TextButton(onPressed: _run, child: Text(tr('Load more'))),
      ),
    );
  }
}
