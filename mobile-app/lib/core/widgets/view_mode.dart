import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import 'list_page_header.dart';

/// Grid (true) or list (false) layout of one browse page, keyed by page
/// (e.g. `community`, `jobs`, `admin-business`). Kept while the app runs.
/// User pages open as a card grid, admin pages as the denser list.
class ViewModeController extends Notifier<bool> {
  ViewModeController(this.page);

  final String page;

  @override
  bool build() => !page.startsWith('admin');

  void toggle() => state = !state;
}

final gridViewProvider = NotifierProvider.family<ViewModeController, bool, String>(ViewModeController.new);

/// Tonal icon button that switches [page] between grid and list.
class ViewModeToggle extends ConsumerWidget {
  const ViewModeToggle({super.key, required this.page});

  final String page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grid = ref.watch(gridViewProvider(page));
    return IconButton.filledTonal(
      style: headerIconStyle(context),
      tooltip: tr(grid ? 'Show as list' : 'Show as grid'),
      icon: Icon(grid ? Icons.view_agenda_outlined : Icons.grid_view_rounded),
      onPressed: () => ref.read(gridViewProvider(page).notifier).toggle(),
    );
  }
}
