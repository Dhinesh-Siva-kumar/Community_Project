import 'package:flutter/material.dart';

/// Brand palette — copied from the web app's
/// `frontend/src/assets/styles/_colors.scss` (amber primary, saffron accent,
/// warm stone neutrals) and its `[data-theme='dark']` token block.
abstract final class AppColors {
  // Amber (primary)
  static const primary = Color(0xFFFBBF24); // amber-400
  static const primaryDark = Color(0xFFF59E0B); // amber-500
  static const primaryDarker = Color(0xFFD97706); // amber-600
  static const primaryLight = Color(0xFFFEF3C7); // amber-100
  static const amber700 = Color(0xFFB45309);
  static const amber900 = Color(0xFF78350F);
  static const onPrimary = Color(0xFF1C1917); // stone-900 — WCAG AA on amber

  // Accent
  static const saffron = Color(0xFFF97316);

  // Warm stone neutrals (light theme)
  static const stone50 = Color(0xFFFAFAF9);
  static const stone100 = Color(0xFFF5F5F4);
  static const stone200 = Color(0xFFE7E5E4);
  static const stone300 = Color(0xFFD6D3D1);
  static const stone400 = Color(0xFFA8A29E);
  static const stone500 = Color(0xFF78716C);
  static const stone600 = Color(0xFF57534E);
  static const stone700 = Color(0xFF44403C);
  static const stone800 = Color(0xFF292524);
  static const stone900 = Color(0xFF1C1917);

  // Dark theme surfaces (web `[data-theme='dark']`)
  static const darkPage = Color(0xFF17140F);
  static const darkLight = Color(0xFF221D17);
  static const darkCard = Color(0xFF1C1917);
  static const darkHover = Color(0xFF292524);
  static const darkBorder = Color(0xFF3D362C);
  static const darkBorderStrong = Color(0xFF4A4038);

  // Status
  static const error = Color(0xFFDC2626);
  static const errorDark = Color(0xFFF87171);
  static const success = Color(0xFF16A34A);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, saffron],
  );
}
