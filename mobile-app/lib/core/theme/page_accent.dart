import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Per-page accent so each directory has its own identity on top of the
/// amber brand: Community amber, Business teal, Jobs indigo, Events violet.
/// Dark mode uses lighter tones to keep text contrast.
enum PageAccent {
  community(AppColors.primaryDarker, AppColors.primary),
  business(Color(0xFF0D9488), Color(0xFF2DD4BF)),
  jobs(Color(0xFF4F46E5), Color(0xFF818CF8)),
  events(Color(0xFF7C3AED), Color(0xFFA78BFA));

  const PageAccent(this.light, this.dark);

  final Color light;
  final Color dark;

  Color of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;

  /// Tinted background for chips and header bands.
  Color softOf(BuildContext context) => of(context).withValues(alpha: 0.12);
}
