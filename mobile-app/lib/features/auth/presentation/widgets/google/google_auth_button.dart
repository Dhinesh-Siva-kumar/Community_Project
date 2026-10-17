import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../../core/network/api_exception.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/extensions.dart';
import '../../../../../core/utils/validators.dart';
import '../../../../../core/widgets/brand_button.dart';
import '../../../data/google_auth_service.dart';
import '../../../domain/entities/auth_entities.dart';
import '../../controllers/auth_controller.dart';
import 'web_button_stub.dart' if (dart.library.js_interop) 'web_button_web.dart';

/// "Continue with Google", the same flow as the web app:
/// Google ID token → `POST /auth/google/initiate` → signed in, or (when the
/// derived username is taken) a username sheet → `POST /auth/google/complete`.
/// The router moves to Home once the auth state changes.
///
/// Hidden when `GOOGLE_WEB_CLIENT_ID` isn't configured.
class GoogleAuthButton extends ConsumerStatefulWidget {
  const GoogleAuthButton({super.key, this.countryId, this.enabled = true, this.label});

  /// Stored on a newly created account (register passes the chosen country).
  final int? countryId;
  final bool enabled;
  final String? label;

  @override
  ConsumerState<GoogleAuthButton> createState() => _GoogleAuthButtonState();
}

class _GoogleAuthButtonState extends ConsumerState<GoogleAuthButton> {
  StreamSubscription<String>? _sub;
  late final Future<void> _ready;
  bool _busy = false;

  /// The web GIS button, built once (see [build]).
  Widget? _webButton;
  static const _webButtonHeight = 48.0;

  GoogleAuthService get _google => ref.read(googleAuthServiceProvider);

  @override
  void initState() {
    super.initState();
    if (!_google.isEnabled) {
      _ready = Future.value();
      return;
    }
    _ready = _google.ensureInitialized().then((_) {
      // Web: the rendered button reports sign-ins through the stream.
      if (mounted && !_google.supportsSignIn) _sub = _google.idTokens.listen(_continue);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _tap() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final token = await _google.signIn();
      if (token != null) await _continue(token);
    } on GoogleSignInException catch (e) {
      if (mounted) context.showSnack(e.description ?? tr('Google sign-in failed. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _continue(String credential) async {
    final auth = ref.read(authControllerProvider.notifier);
    if (mounted) setState(() => _busy = true);
    try {
      final outcome = await auth.googleInitiate(credential: credential, countryId: widget.countryId);
      if (outcome is GoogleNeedsUsername && mounted) {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          useSafeArea: true,
          builder: (_) => _UsernameSheet(
            suggested: outcome.suggestedUsername,
            onSubmit: (username) => auth.completeGoogleSignUp(
              credential: credential,
              username: username,
              countryId: widget.countryId,
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_google.isEnabled) return const SizedBox.shrink();
    return FutureBuilder(
      future: _ready,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox(height: kIsWeb ? _webButtonHeight : 56);
        }
        if (snap.hasError) return const SizedBox.shrink();
        if (!_google.supportsSignIn) {
          // Web: Google's own button lives in an iframe that re-renders (and
          // briefly collapses) whenever its widget is recreated. Create it
          // once, keep it mounted, and give it a fixed slot so typing in the
          // form (which rebuilds the page) can never change the layout.
          return SizedBox(
            height: _webButtonHeight,
            child: LayoutBuilder(
              builder: (context, c) {
                _webButton ??= buildGoogleWebButton(width: c.maxWidth);
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    ?_webButton,
                    if (_busy)
                      Positioned.fill(
                        child: ColoredBox(
                          color: Theme.of(context).colorScheme.surface,
                          child: const Center(
                            child: SizedBox.square(
                              dimension: 28,
                              child: CircularProgressIndicator(strokeWidth: 2.5),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          );
        }
        return OutlinedButton(
          onPressed: widget.enabled && !_busy ? _tap : null,
          child: _busy
              ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SvgPicture.string(_googleLogo, width: 20, height: 20),
                    const SizedBox(width: 12),
                    Flexible(child: Text(widget.label ?? tr('Continue with Google'), overflow: TextOverflow.ellipsis)),
                  ],
                ),
        );
      },
    );
  }
}

/// Lets a Google sign-up pick a free username.
class _UsernameSheet extends StatefulWidget {
  const _UsernameSheet({required this.suggested, required this.onSubmit});

  final String suggested;
  final Future<void> Function(String username) onSubmit;

  @override
  State<_UsernameSheet> createState() => _UsernameSheetState();
}

class _UsernameSheetState extends State<_UsernameSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.suggested);
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_controller.text.trim());
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('Choose a username'),
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              tr('Pick a username to finish signing up with Google.'),
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _controller,
              enabled: !_submitting,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              maxLength: 20,
              inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
              decoration: InputDecoration(
                labelText: tr('Username'),
                prefixIcon: const Icon(Icons.alternate_email, color: AppColors.primaryDarker),
                helperText: tr('3–20 letters, numbers or underscores'),
              ),
              validator: Validators.username,
              forceErrorText: _error,
              onChanged: (_) => setState(() => _error = null),
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 16),
            BrandButton(label: tr('Finish sign up'), loading: _submitting, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}

/// Google "G" mark (official colours).
const _googleLogo = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
<path fill="#FFC107" d="M43.6 20.5H42V20H24v8h11.3C33.7 32.7 29.2 36 24 36c-6.6 0-12-5.4-12-12s5.4-12 12-12c3.1 0 5.8 1.2 7.9 3.1l5.7-5.7C34 6.1 29.3 4 24 4 12.9 4 4 12.9 4 24s8.9 20 20 20 20-8.9 20-20c0-1.3-.1-2.4-.4-3.5z"/>
<path fill="#FF3D00" d="M6.3 14.7l6.6 4.8C14.7 15.1 19 12 24 12c3.1 0 5.8 1.2 7.9 3.1l5.7-5.7C34 6.1 29.3 4 24 4 16.3 4 9.7 8.3 6.3 14.7z"/>
<path fill="#4CAF50" d="M24 44c5.2 0 9.9-2 13.4-5.2l-6.2-5.2C29.2 35.1 26.7 36 24 36c-5.2 0-9.6-3.3-11.3-7.9l-6.5 5C9.5 39.6 16.2 44 24 44z"/>
<path fill="#1976D2" d="M43.6 20.5H42V20H24v8h11.3c-.8 2.2-2.2 4.2-4.1 5.6l6.2 5.2C37 39.2 44 34 44 24c0-1.3-.1-2.4-.4-3.5z"/>
</svg>
''';
