import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Material 3 themes matching the web app. Headings use Poppins and body
/// text uses Inter, both bundled in `assets/fonts/`.
abstract final class AppTheme {
  static const headingFont = 'Poppins';
  static const bodyFont = 'Inter';

  static ThemeData get light => _build(
        const ColorScheme(
          brightness: Brightness.light,
          primary: AppColors.primary,
          onPrimary: AppColors.onPrimary,
          primaryContainer: AppColors.primaryLight,
          onPrimaryContainer: AppColors.amber900,
          secondary: AppColors.saffron,
          onSecondary: Colors.white,
          tertiary: AppColors.primaryDarker,
          onTertiary: Colors.white,
          error: AppColors.error,
          onError: Colors.white,
          errorContainer: Color(0xFFFEE2E2),
          onErrorContainer: Color(0xFF7F1D1D),
          surface: Colors.white,
          onSurface: AppColors.stone900,
          onSurfaceVariant: AppColors.stone600,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: AppColors.stone50,
          surfaceContainer: AppColors.stone100,
          surfaceContainerHigh: AppColors.stone100,
          surfaceContainerHighest: AppColors.stone200,
          outline: AppColors.stone300,
          outlineVariant: AppColors.stone200,
          inverseSurface: AppColors.stone900,
          onInverseSurface: AppColors.stone100,
          inversePrimary: AppColors.primaryDarker,
        ),
        scaffold: AppColors.stone50,
        // Amber-400 is too light to read as link text on white.
        link: AppColors.amber700,
      );

  static ThemeData get dark => _build(
        const ColorScheme(
          brightness: Brightness.dark,
          primary: AppColors.primary,
          onPrimary: AppColors.onPrimary,
          primaryContainer: AppColors.amber900,
          onPrimaryContainer: AppColors.primaryLight,
          secondary: AppColors.saffron,
          onSecondary: AppColors.stone900,
          tertiary: AppColors.primaryDark,
          onTertiary: AppColors.stone900,
          error: AppColors.errorDark,
          onError: AppColors.stone900,
          errorContainer: Color(0xFF450A0A),
          onErrorContainer: Color(0xFFFECACA),
          surface: AppColors.darkCard,
          onSurface: AppColors.stone100,
          onSurfaceVariant: AppColors.stone400,
          surfaceContainerLowest: AppColors.darkPage,
          surfaceContainerLow: AppColors.darkLight,
          surfaceContainer: AppColors.darkLight,
          surfaceContainerHigh: AppColors.darkHover,
          surfaceContainerHighest: AppColors.darkHover,
          outline: AppColors.darkBorderStrong,
          outlineVariant: AppColors.darkBorder,
          inverseSurface: AppColors.stone100,
          onInverseSurface: AppColors.stone900,
          inversePrimary: AppColors.primaryDarker,
        ),
        scaffold: AppColors.darkPage,
        link: AppColors.primary,
      );

  static ThemeData _build(
    ColorScheme scheme, {
    required Color scaffold,
    required Color link,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: bodyFont,
      scaffoldBackgroundColor: scaffold,
    );

    TextStyle? heading(TextStyle? s, FontWeight w) =>
        s?.copyWith(fontFamily: headingFont, fontWeight: w, color: scheme.onSurface);

    final text = base.textTheme.copyWith(
      displaySmall: heading(base.textTheme.displaySmall, FontWeight.w700),
      headlineLarge: heading(base.textTheme.headlineLarge, FontWeight.w700),
      headlineMedium: heading(base.textTheme.headlineMedium, FontWeight.w700),
      headlineSmall: heading(base.textTheme.headlineSmall, FontWeight.w600),
      titleLarge: heading(base.textTheme.titleLarge, FontWeight.w600),
      titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    );

    final radius = BorderRadius.circular(12);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 24, vertical: 14);
    const buttonText = TextStyle(
      fontFamily: bodyFont,
      fontSize: 16,
      fontWeight: FontWeight.w600,
    );
    const minButtonSize = Size(64, 52);

    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffold,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: scheme.primary.withValues(alpha: 0.45),
          disabledForegroundColor: scheme.onPrimary.withValues(alpha: 0.6),
          minimumSize: minButtonSize,
          padding: buttonPadding,
          textStyle: buttonText,
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          minimumSize: minButtonSize,
          padding: buttonPadding,
          textStyle: buttonText,
          side: BorderSide(color: scheme.outline),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: link,
          textStyle: buttonText.copyWith(fontSize: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(borderRadius: radius),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: AppColors.primaryDark, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.error)
                ? scheme.error
                : states.contains(WidgetState.focused)
                    ? link
                    : scheme.onSurfaceVariant,
          ),
        ),
        errorMaxLines: 3,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    );
  }

  /// Link-style text colour for the current theme (amber-700 / amber-400).
  static Color linkColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppColors.primary
          : AppColors.amber700;
}
