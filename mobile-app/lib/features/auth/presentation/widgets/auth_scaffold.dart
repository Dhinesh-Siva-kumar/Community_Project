import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_logo.dart';

/// Page shell for the sign-in screens (login, register, forgot password).
///
/// The welcome screen's Chennai skyline fills the screen behind a white
/// sheet anchored to the bottom; the [title] and [subtitle] sit in white just
/// above it. Short forms leave the photo showing above them, long ones
/// scroll. Inputs are white with a soft border and an amber focus ring. The
/// back button is pinned so it stays reachable on long forms.
///
/// [step] / [steps] show "Step 1 of 3" and a progress bar for multi-step
/// flows.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.showBack = true,
    this.onBack,
    this.step,
    this.steps,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final bool showBack;

  /// Overrides the default back action (e.g. to step back inside a flow).
  final VoidCallback? onBack;
  final int? step;
  final int? steps;

  static const _radius = 28.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final top = MediaQuery.paddingOf(context).top;
    final hasSteps = step != null && steps != null;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: GestureDetector(
        // Tap outside a field to dismiss the keyboard.
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: Stack(
          children: [
            LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Stack(
                    children: [
                      // The photo fills the first screen behind everything;
                      // the sheet covers its lower part.
                      Positioned(top: 0, left: 0, right: 0, height: constraints.maxHeight, child: const _Photo()),
                      ConstrainedBox(
                        constraints: BoxConstraints(minHeight: constraints.maxHeight),
                        child: Column(
                          // Short forms sit at the bottom with the photo above
                          // them; long ones simply scroll.
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: EdgeInsets.fromLTRB(16, top + 8, 16, 0),
                              child: SizedBox(
                                height: 48,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: hasSteps ? _StepChip(step: step!, steps: steps!) : const _LogoBadge(),
                                ),
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _Title(title: title, subtitle: subtitle),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: scheme.surface,
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(_radius)),
                                  ),
                                  child: SafeArea(
                                    top: false,
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                                      child: Center(
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(maxWidth: AppConstants.maxContentWidth),
                                          child: Theme(
                                            data: _formTheme(theme),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.stretch,
                                              children: [
                                                if (hasSteps) ...[
                                                  _StepBar(step: step!, steps: steps!),
                                                  const SizedBox(height: 22),
                                                ],
                                                ...children,
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Pinned: a white disc reads on both the photo and the sheet.
            if (showBack)
              Positioned(
                top: top + 8,
                left: 12,
                child: Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  elevation: 3,
                  shadowColor: Colors.black38,
                  child: BackButton(color: AppColors.stone900, onPressed: onBack ?? () => Navigator.maybePop(context)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// White inputs with a soft border and amber focus ring; amber buttons
  /// (screens use the gradient `BrandButton` for the main action).
  static ThemeData _formTheme(ThemeData theme) {
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(14);
    OutlineInputBorder border(Color color, [double width = 1.2]) => OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: color, width: width),
    );
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    final label = theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    return theme.copyWith(
      inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        border: border(scheme.outlineVariant),
        enabledBorder: border(scheme.outlineVariant),
        disabledBorder: border(scheme.outlineVariant.withValues(alpha: 0.5)),
        focusedBorder: border(AppColors.primaryDark, 1.8),
        errorBorder: border(scheme.error),
        focusedErrorBorder: border(scheme.error, 1.8),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith(
          (s) => TextStyle(
            color: s.contains(WidgetState.error)
                ? scheme.error
                : s.contains(WidgetState.focused)
                ? AppColors.amber700
                : scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        prefixIconColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.focused) ? AppColors.primaryDarker : scheme.onSurfaceVariant,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          minimumSize: const Size.fromHeight(56),
          shape: shape,
          elevation: 0,
          textStyle: label,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          backgroundColor: scheme.surface,
          minimumSize: const Size.fromHeight(56),
          shape: shape,
          side: BorderSide(color: scheme.outline),
          textStyle: label,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.amber700,
          textStyle: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// The welcome photo, shaded at the top (status bar, chips) and towards the
/// bottom where the white title sits.
class _Photo extends StatelessWidget {
  const _Photo();

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image.asset(
        'assets/images/mobile-view.png',
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.2),
        excludeFromSemantics: true,
      ),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, 0.25, 0.55, 1],
            colors: [Color(0x80000000), Color(0x14000000), Color(0x8C000000), Color(0xE61C1917)],
          ),
        ),
      ),
    ],
  );
}

/// White page title over the photo, just above the sheet.
class _Title extends StatelessWidget {
  const _Title({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppConstants.maxContentWidth),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    height: 1.15,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.9), height: 1.4),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// White pill with the logo and app name (top-right of the header).
class _LogoBadge extends StatelessWidget {
  const _LogoBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
    decoration: const ShapeDecoration(color: Colors.white, shape: StadiumBorder()),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppLogo(size: 26),
        const SizedBox(width: 6),
        Text(
          AppConstants.appName,
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(fontWeight: FontWeight.w800, color: AppColors.stone900),
        ),
      ],
    ),
  );
}

/// "Step 1 of 3" chip in the header.
class _StepChip extends StatelessWidget {
  const _StepChip({required this.step, required this.steps});

  final int step;
  final int steps;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: const ShapeDecoration(color: Colors.white, shape: StadiumBorder()),
    child: Text(
      stepLabel(step, steps),
      style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.amber900, fontWeight: FontWeight.w800),
    ),
  );
}

/// "Step 1 of 2" ("படி 1 / 2").
String stepLabel(int step, int steps) =>
    currentLanguage == AppLanguage.ta ? 'படி $step / $steps' : 'Step $step of $steps';

/// Segmented progress for multi-step flows.
class _StepBar extends StatelessWidget {
  const _StepBar({required this.step, required this.steps});

  final int step;
  final int steps;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: stepLabel(step, steps),
      child: Row(
        children: [
          for (var i = 1; i <= steps; i++) ...[
            if (i > 1) const SizedBox(width: 6),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 5,
                decoration: BoxDecoration(
                  gradient: i <= step ? AppColors.brandGradient : null,
                  color: i <= step ? null : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "── label ──" divider between sections of a sign-in sheet.
class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        const Expanded(child: Divider()),
        Flexible(
          flex: 3,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// Shield icon + reassurance line at the bottom of a sign-in sheet.
class TrustNote extends StatelessWidget {
  const TrustNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.verified_user_rounded, size: 16, color: AppColors.success),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
      ],
    );
  }
}

/// "Question? Action" line, e.g. "Don't have an account? Create account".
class AuthSwitchLink extends StatelessWidget {
  const AuthSwitchLink({super.key, required this.question, required this.action, this.onPressed});

  final String question;
  final String action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(question, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        TextButton(onPressed: onPressed, child: Text(action)),
      ],
    );
  }
}
