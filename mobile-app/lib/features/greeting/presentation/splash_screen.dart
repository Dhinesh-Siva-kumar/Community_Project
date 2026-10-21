import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../auth/presentation/controllers/auth_controller.dart';

/// Checks the stored token (→ `GET /auth/me`). The router then moves on to
/// Home or Greeting as soon as the auth state is known.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    setState(() => _error = null);
    try {
      await ref.read(authControllerProvider.notifier).restoreSession();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      // Same warm wash as the greeting, so the hand-off is seamless.
      backgroundColor: dark ? AppColors.darkPage : AppColors.stone50,
      body: SafeArea(
        child: _error != null
            ? ErrorView(message: _error!, onRetry: _restore)
            : const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppLogo(size: 96),
                    SizedBox(height: 32),
                    SizedBox.square(
                      dimension: 28,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
