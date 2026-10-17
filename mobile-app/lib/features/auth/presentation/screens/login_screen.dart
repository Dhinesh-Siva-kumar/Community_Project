import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/brand_button.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../../../core/widgets/password_field.dart';
import '../../data/google_auth_service.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/google/google_auth_button.dart';
import '../widgets/server_errors.dart';

/// `POST /auth/login` with `{ identifier, password }`.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _submitting = false;
  ServerErrors _errors = ServerErrors.none;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Rebuilds only when there is an error to clear, so typing doesn't
  /// re-layout the whole page on every keystroke.
  void _clearError(String field) {
    if (_errors[field] != null) setState(() => _errors = _errors.without(field));
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _errors = ServerErrors.none);
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .login(identifier: _identifier.text.trim(), password: _password.text);
      TextInput.finishAutofillContext();
      // The router redirects to Home once the auth state changes.
    } on ApiException catch (e) {
      if (mounted) setState(() => _errors = ServerErrors.from(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: tr('Welcome back'),
      subtitle: tr('Log in with your username or email.'),
      children: [
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_errors.general != null) ...[ErrorBanner(message: _errors.general!), const SizedBox(height: 16)],
                TextFormField(
                  controller: _identifier,
                  enabled: !_submitting,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.username, AutofillHints.email],
                  decoration: InputDecoration(
                    labelText: tr('Username or email'),
                    hintText: tr('e.g. kavin_raj or you@email.com'),
                    prefixIcon: const Icon(Icons.alternate_email_rounded),
                  ),
                  validator: Validators.identifier,
                  forceErrorText: _errors['identifier'],
                  onChanged: (_) => _clearError('identifier'),
                ),
                const SizedBox(height: 14),
                PasswordField(
                  controller: _password,
                  enabled: !_submitting,
                  validator: Validators.loginPassword,
                  forceErrorText: _errors['password'],
                  onChanged: (_) => _clearError('password'),
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _submitting ? null : () => context.push(AppRoutes.forgotPassword),
                    child: Text(tr('Forgot password?')),
                  ),
                ),
                const SizedBox(height: 8),
                BrandButton(
                  label: tr('Login'),
                  icon: Icons.arrow_forward_rounded,
                  loading: _submitting,
                  onPressed: _submit,
                ),
                if (ref.watch(googleAuthServiceProvider).isEnabled) ...[
                  const SizedBox(height: 20),
                  AuthDivider(label: tr('or')),
                  const SizedBox(height: 20),
                  GoogleAuthButton(enabled: !_submitting),
                ],
                const SizedBox(height: 16),
                AuthSwitchLink(
                  question: tr("Don't have an account?"),
                  action: tr('Create account'),
                  onPressed: _submitting ? null : () => context.pushReplacement(AppRoutes.register),
                ),
                const SizedBox(height: 8),
                TrustNote(text: tr('Your account is protected and private.')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
