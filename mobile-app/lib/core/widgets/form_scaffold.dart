import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

/// Page shell for form screens: safe area, keyboard-aware scrolling, and a
/// centred column capped at [AppConstants.maxContentWidth] on large phones.
class FormScaffold extends StatelessWidget {
  const FormScaffold({
    super.key,
    required this.children,
    this.title,
    this.showBack = true,
    this.onBack,
  });

  final List<Widget> children;
  final String? title;
  final bool showBack;

  /// Overrides the default back action (e.g. to step back inside a flow).
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: showBack
            ? BackButton(onPressed: onBack ?? () => Navigator.maybePop(context))
            : null,
        title: title != null ? Text(title!) : null,
      ),
      body: SafeArea(
        top: false,
        child: GestureDetector(
          // Tap outside a field to dismiss the keyboard.
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.translucent,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppConstants.maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Heading + subtitle block at the top of each form screen.
class FormHeader extends StatelessWidget {
  const FormHeader({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.headlineMedium),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(
              subtitle!,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
