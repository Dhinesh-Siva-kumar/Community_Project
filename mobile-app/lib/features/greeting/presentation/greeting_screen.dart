import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/brand_button.dart';
import '../../auth/presentation/controllers/auth_controller.dart';

/// Welcome screen: a full-bleed Chennai skyline photo with the brand pill
/// and language toggle on top, fading into the headline and the Login /
/// Create account actions. Fully static.
class GreetingScreen extends ConsumerStatefulWidget {
  const GreetingScreen({super.key});

  @override
  ConsumerState<GreetingScreen> createState() => _GreetingScreenState();
}

class _GreetingScreenState extends ConsumerState<GreetingScreen> {
  @override
  void initState() {
    super.initState();
    final auth = ref.read(authControllerProvider);
    if (auth is Unauthenticated && auth.sessionExpired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.showSnack(tr('Your session has expired. Please log in again.'));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final photoHeight = (constraints.maxHeight * 0.58).clamp(300.0, 560.0);
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Stack(
                children: [
                  // The photo runs under the top of the text and fades into
                  // the page, so the headline continues straight out of it.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: photoHeight + _Backdrop.fadeOverlap,
                    child: const _Backdrop(),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: photoHeight,
                          child: const SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                              child: Align(alignment: Alignment.topCenter, child: _TopBar()),
                            ),
                          ),
                        ),
                        SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: AppConstants.maxContentWidth),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      tr('Connecting people across the world'),
                                      style: theme.textTheme.headlineMedium?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        height: 1.15,
                                        letterSpacing: -0.8,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      tr('Jobs, friends, guidance and support abroad — by Tamils, for Tamils.'),
                                      style: theme.textTheme.bodyLarge?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        height: 1.45,
                                      ),
                                    ),
                                    const SizedBox(height: 28),
                                    BrandButton(
                                      label: tr('Login'),
                                      icon: Icons.arrow_forward_rounded,
                                      onPressed: () => context.push(AppRoutes.login),
                                    ),
                                    const SizedBox(height: 12),
                                    OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size.fromHeight(56),
                                        backgroundColor: scheme.surface,
                                        foregroundColor: scheme.onSurface,
                                        side: BorderSide(color: scheme.outline, width: 1.2),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                        textStyle: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                                      ),
                                      onPressed: () => context.push(AppRoutes.register),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          const Icon(
                                            Icons.person_add_alt_1_rounded,
                                            size: 20,
                                            color: AppColors.primaryDarker,
                                          ),
                                          const SizedBox(width: 10),
                                          Flexible(child: Text(tr('Create account'), overflow: TextOverflow.ellipsis)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The photo with a light shade at the top (so the status bar and chips stay
/// readable) and a fade into the page colour at the bottom.
///
/// Photo: "Chennai-Skyline-from-Mount" by Karthikeyan321, CC BY 4.0
/// (https://commons.wikimedia.org/wiki/File:Chennai-Skyline-from-Mount.jpg),
/// credited in the app's licences in `main.dart`.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  /// How far the photo extends below its section, under the headline.
  static const fadeOverlap = 88.0;

  @override
  Widget build(BuildContext context) {
    final page = Theme.of(context).colorScheme.surface;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Pre-cropped portrait of the city (1200×1638) so nothing is upscaled.
        Image.asset(
          'assets/images/mobile-view.png',
          fit: BoxFit.cover,
          alignment: const Alignment(0, -0.2),
          excludeFromSemantics: true,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, 0.22, 0.62, 0.86, 1],
              colors: [
                Colors.black.withValues(alpha: 0.38),
                Colors.black.withValues(alpha: 0),
                page.withValues(alpha: 0),
                page.withValues(alpha: 0.85),
                page,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Brand pill (logo + name) and the language toggle.
class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Flexible(
        child: Container(
          padding: const EdgeInsets.fromLTRB(5, 5, 16, 5),
          decoration: const ShapeDecoration(
            color: Colors.white,
            shape: StadiumBorder(),
            shadows: [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 4))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
              child: const AppLogo(size: 30),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                AppConstants.appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: AppColors.stone900,
                ),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(width: 12),
      const _LanguageToggle(),
    ]);
  }
}

/// Segmented English / தமிழ் switch: both options visible, the active one
/// filled with the brand gradient.
class _LanguageToggle extends ConsumerWidget {
  const _LanguageToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider);
    Widget option(AppLanguage value, String label) {
      final active = lang == value;
      return Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          onTap: active ? null : () => ref.read(languageProvider.notifier).toggle(),
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 36,
            constraints: const BoxConstraints(minWidth: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              gradient: active ? AppColors.brandGradient : null,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: active ? AppColors.onPrimary : AppColors.stone600,
                  ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const ShapeDecoration(
        color: Colors.white,
        shape: StadiumBorder(),
        shadows: [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 4))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        option(AppLanguage.en, 'EN'),
        option(AppLanguage.ta, 'தமிழ்'),
      ]),
    );
  }
}
