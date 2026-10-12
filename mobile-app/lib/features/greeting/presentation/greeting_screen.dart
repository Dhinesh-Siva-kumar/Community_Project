import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_logo.dart';
import '../../auth/presentation/controllers/auth_controller.dart';

/// Welcome screen: logo, tagline, Login / Create account.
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

    final lang = ref.watch(languageProvider);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        actions: [
          TextButton.icon(
            onPressed: () => ref.read(languageProvider.notifier).toggle(),
            icon: const Icon(Icons.translate, size: 18),
            label: Text(lang == AppLanguage.en ? 'தமிழ்' : 'English'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              // Fill the screen on tall phones, scroll on short ones.
              constraints: BoxConstraints(minHeight: constraints.maxHeight - 48),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppConstants.maxContentWidth),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 24),
                      Column(
                        children: [
                          const AppLogo(size: 104),
                          const SizedBox(height: 28),
                          ShaderMask(
                            shaderCallback: AppColors.brandGradient.createShader,
                            child: Text(
                              AppConstants.appName,
                              style: theme.textTheme.displaySmall?.copyWith(
                                color: Colors.white,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppConstants.tagline,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            tr('Jobs, friends, guidance and support abroad — '
                            'by Tamils, for Tamils.'),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 48),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton(
                            onPressed: () => context.push(AppRoutes.login),
                            child: Text(tr('Login')),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: () => context.push(AppRoutes.register),
                            child: Text(tr('Create account')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
