import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../theme/page_accent.dart';
import 'view_mode.dart';

/// Themes a browse page's header with its [accent]: pill scope tabs with a
/// tinted selected segment and check-free, accent-filled filter chips.
class ListHeaderTheme extends StatelessWidget {
  const ListHeaderTheme({super.key, required this.accent, required this.child});

  final PageAccent accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = accent.of(context);
    final soft = accent.softOf(context);
    final label = theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600);

    return Theme(
      data: theme.copyWith(
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            shape: const WidgetStatePropertyAll(StadiumBorder()),
            side: WidgetStatePropertyAll(BorderSide(color: scheme.outlineVariant)),
            textStyle: WidgetStatePropertyAll(label),
            backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? soft : scheme.surface,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? color : scheme.onSurfaceVariant,
            ),
          ),
        ),
        chipTheme: theme.chipTheme.copyWith(
          showCheckmark: false,
          shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
          backgroundColor: scheme.surface,
          selectedColor: soft,
          labelStyle: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
          secondaryLabelStyle: theme.textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
        ),
      ),
      child: child,
    );
  }
}

/// Pill search field, a tonal Filters button with the active-filter count
/// and the grid / list toggle.
class SearchFilterBar extends StatelessWidget {
  const SearchFilterBar({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.accent,
    required this.filterCount,
    required this.onFilters,
    required this.viewModePage,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final PageAccent accent;
  final int filterCount;
  final VoidCallback onFilters;
  final String viewModePage;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const pill = BorderRadius.all(Radius.circular(28));
    return Row(children: [
      Expanded(
        child: ValueListenableBuilder(
          valueListenable: controller,
          builder: (context, value, _) => TextField(
            controller: controller,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: value.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: tr('Clear'),
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                    ),
              isDense: true,
              filled: true,
              fillColor: scheme.surfaceContainer,
              border: const OutlineInputBorder(borderRadius: pill, borderSide: BorderSide.none),
              enabledBorder: const OutlineInputBorder(borderRadius: pill, borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: pill,
                borderSide: BorderSide(color: accent.of(context), width: 1.5),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      Badge(
        isLabelVisible: filterCount > 0,
        label: Text('$filterCount'),
        child: IconButton.filledTonal(
          tooltip: tr('Filters'),
          style: headerIconStyle(context),
          icon: const Icon(Icons.tune),
          onPressed: onFilters,
        ),
      ),
      const SizedBox(width: 8),
      ViewModeToggle(page: viewModePage),
    ]);
  }
}

/// Rounded-square tonal style shared by the header's icon buttons.
ButtonStyle headerIconStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return IconButton.styleFrom(
    backgroundColor: scheme.surfaceContainer,
    foregroundColor: scheme.onSurface,
    minimumSize: const Size(46, 46),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );
}
