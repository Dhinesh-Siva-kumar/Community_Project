import 'package:flutter/material.dart';

/// Scrollable dashboard column, centred and capped at 720 px on wide screens.
///
/// Builds every section up front (a dashboard is a handful of cards, not an
/// endless list): a lazy ListView would dispose off-screen sections, and
/// their auto-disposed providers would re-fetch on every scroll back.
class DashboardListView extends StatelessWidget {
  const DashboardListView({super.key, required this.children});

  final List<Widget> children;

  static const maxWidth = 720.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = ((constraints.maxWidth - maxWidth) / 2).clamp(16.0, double.infinity);
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(side, 16, side, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0) const SizedBox(height: 16),
                child,
              ],
            ],
          ),
        );
      },
    );
  }
}
