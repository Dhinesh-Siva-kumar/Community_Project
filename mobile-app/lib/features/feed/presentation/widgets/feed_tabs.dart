import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../controllers/feed_controller.dart';

/// Horizontal filter chips above the stream (All / Popular / Help / …).
class FeedTabs extends ConsumerWidget {
  const FeedTabs({super.key});

  static Color colorOf(FeedTab tab) => switch (tab) {
        FeedTab.all => const Color(0xFF0284C7),
        FeedTab.popular => const Color(0xFFEA580C),
        FeedTab.help => const Color(0xFFCA8A04),
        FeedTab.emergency => const Color(0xFFDC2626),
        FeedTab.enquiry => const Color(0xFF7C3AED),
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(feedTabProvider);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final tab in FeedTab.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(tr(tab.label)),
                selected: tab == selected,
                showCheckmark: false,
                selectedColor: colorOf(tab).withValues(alpha: 0.16),
                labelStyle: TextStyle(
                  color: tab == selected ? colorOf(tab) : null,
                  fontWeight: tab == selected ? FontWeight.w600 : FontWeight.w500,
                ),
                side: BorderSide(
                  color: tab == selected
                      ? colorOf(tab)
                      : Theme.of(context).colorScheme.outlineVariant,
                ),
                onSelected: (_) => ref.read(feedTabProvider.notifier).select(tab),
              ),
            ),
        ],
      ),
    );
  }
}
