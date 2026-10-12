import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../../../core/widgets/form_scaffold.dart';
import '../../../../core/widgets/loading_button.dart';
import '../../../../core/widgets/password_field.dart';
import '../controllers/auth_controller.dart';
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

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _errors = ServerErrors.none);
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    try {
      await ref.read(authControllerProvider.notifier).login(
            identifier: _identifier.text.trim(),
            password: _password.text,
          );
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
    return FormScaffold(
      children: [
        FormHeader(
          title: tr('Welcome back'),
          subtitle: tr('Log in with your username or email.'),
        ),
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_errors.general != null) ...[
                  ErrorBanner(message: _errors.general!),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _identifier,
                  enabled: !_submitting,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.username, AutofillHints.email],
                  decoration: InputDecoration(
                    labelText: tr('Username or email'),
                    prefixIcon: const Icon(Icons.person_outline),
                  ),
                  validator: Validators.identifier,
                  forceErrorText: _errors['identifier'],
                  onChanged: (_) => setState(() => _errors = _errors.without('identifier')),
                ),
                const SizedBox(height: 16),
                PasswordField(
                  controller: _password,
                  enabled: !_submitting,
                  validator: Validators.loginPassword,
                  forceErrorText: _errors['password'],
                  onChanged: (_) => setState(() => _errors = _errors.without('password')),
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _submitting
                        ? null
                        : () => context.push(AppRoutes.forgotPassword),
                    child: Text(tr('Forgot password?')),
                  ),
                ),
                const SizedBox(height: 8),
                LoadingButton(label: tr('Login'), loading: _submitting, onPressed: _submit),
                const SizedBox(height: 24),
                // Wrap, not Row: flows onto two lines on narrow screens / large text.
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(tr("Don't have an account?")),
                    TextButton(
                      onPressed: _submitting
                          ? null
                          : () => context.pushReplacement(AppRoutes.register),
                      child: Text(tr('Create account')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
