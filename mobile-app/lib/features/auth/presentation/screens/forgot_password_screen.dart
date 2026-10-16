import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/brand_button.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../../../core/widgets/password_field.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/auth_entities.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/server_errors.dart';

enum _Step { identify, details, otp }

/// Same flow as the web app's forgot-password page:
///   1. username/email  → `GET /auth/lookup-user` (finds the account's dial code)
///   2. phone + new pwd → `POST /auth/forgot-password/send-otp`
///   3. OTP             → `POST /auth/reset-password/verify`
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  static const _fIdentifier = 'usernameOrEmail';
  static const _fPhone = 'phoneNumber';
  static const _fPassword = 'newPassword';
  static const _fOtp = 'otp';

  final _identifyKey = GlobalKey<FormState>();
  final _detailsKey = GlobalKey<FormState>();
  final _otpKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _otp = TextEditingController();

  _Step _step = _Step.identify;
  bool _submitting = false;
  ServerErrors _errors = ServerErrors.none;

  UserLookup? _lookup;
  String? _sentTo;
  String? _devOtp;
  DateTime? _otpExpiresAt;
  DateTime? _resendAvailableAt;

  @override
  void dispose() {
    for (final c in [_identifier, _phone, _password, _confirm, _otp]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Dial code of the account's country; null if the account has none, in
  /// which case the user types the full international number.
  String? get _dialCode => _lookup?.dialCode;

  String get _fullPhone {
    final digits = Validators.digitsOnly(_phone.text);
    return _dialCode != null ? '$_dialCode$digits' : '+$digits';
  }

  /// Rebuilds only when there is an error to clear, so typing doesn't
  /// re-layout the whole page on every keystroke.
  void _clearError(String field) {
    if (_errors[field] != null) setState(() => _errors = _errors.without(field));
  }

  /// Runs [action] with the loading flag set and API errors routed to the form.
  Future<void> _run(Future<void> Function() action) async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _errors = ServerErrors.none;
    });
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) setState(() => _errors = ServerErrors.from(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _findAccount() {
    if (!_identifyKey.currentState!.validate()) return;
    _run(() async {
      final lookup = await ref.read(authRepositoryProvider).lookupUser(_identifier.text);
      if (!mounted) return;
      if (!lookup.found) {
        setState(() => _errors = const ServerErrors(
              fields: {_fIdentifier: 'No account found with that username or email'},
            ));
        return;
      }
      setState(() {
        _lookup = lookup;
        _step = _Step.details;
      });
    });
  }

  void _sendCode() {
    if (!_detailsKey.currentState!.validate()) return;
    _run(() async {
      final phone = _fullPhone;
      final dispatch = await ref.read(authRepositoryProvider).sendPasswordResetOtp(
            usernameOrEmail: _identifier.text,
            phoneNumber: phone,
          );
      if (!mounted) return;
      final now = DateTime.now();
      setState(() {
        _sentTo = phone;
        _devOtp = dispatch.devOtp;
        _otp.clear();
        _otpExpiresAt = now.add(AppConstants.otpLifetime);
        _resendAvailableAt = now.add(AppConstants.otpResendCooldown);
        _step = _Step.otp;
      });
    });
  }

  Future<void> _resend() async {
    await _run(() async {
      final dispatch = await ref.read(authRepositoryProvider).sendPasswordResetOtp(
            usernameOrEmail: _identifier.text,
            phoneNumber: _sentTo!,
          );
      if (!mounted) return;
      final now = DateTime.now();
      setState(() {
        _devOtp = dispatch.devOtp;
        _otp.clear();
        _otpExpiresAt = now.add(AppConstants.otpLifetime);
        _resendAvailableAt = now.add(AppConstants.otpResendCooldown);
      });
      context.showSnack(tr('A new code has been sent.'));
    });
  }

  Future<void> _reset() async {
    if (!_otpKey.currentState!.validate()) return;
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _errors = ServerErrors.none;
    });
    try {
      await ref.read(authRepositoryProvider).resetPassword(
            usernameOrEmail: _identifier.text,
            phoneNumber: _sentTo!,
            otp: _otp.text.trim(),
            newPassword: _password.text,
          );
      if (!mounted) return;
      context.showSnack(tr('Password updated. Please log in with your new password.'));
      context.pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.message.toLowerCase().contains('too many')) {
          _step = _Step.details;
          _errors = const ServerErrors(
            general: 'Too many incorrect attempts. Please request a new code.',
          );
        } else if (e.code == 'OTP_VERIFICATION_FAILED') {
          _errors = ServerErrors(fields: {_fOtp: e.message});
        } else {
          _errors = ServerErrors.from(e);
        }
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _stepBack() {
    if (_submitting) return;
    setState(() {
      _errors = ServerErrors.none;
      _step = _step == _Step.otp ? _Step.details : _Step.identify;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == _Step.identify && !_submitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stepBack();
      },
      child: AuthScaffold(
        title: switch (_step) {
          _Step.identify => tr('Forgot password'),
          _Step.details => tr('Reset password'),
          _Step.otp => tr('Verify your number'),
        },
        subtitle: switch (_step) {
          _Step.identify => tr('Find your account to get started.'),
          _Step.details => tr('Enter the mobile number on your account'
              '${_lookup?.countryName != null ? ' (${_lookup!.countryName})' : ''}'
              ' and choose a new password.'),
          _Step.otp => tr('Enter the 6-digit code we sent to your phone.'),
        },
        onBack: _step == _Step.identify ? null : _stepBack,
        step: _step.index + 1,
        steps: _Step.values.length,
        children: [
          switch (_step) {
            _Step.identify => _buildIdentify(),
            _Step.details => _buildDetails(),
            _Step.otp => OtpStep(
                formKey: _otpKey,
                controller: _otp,
                sentTo: _sentTo!,
                devOtp: _devOtp,
                expiresAt: _otpExpiresAt!,
                resendAvailableAt: _resendAvailableAt!,
                submitting: _submitting,
                generalError: _errors.general,
                otpError: _errors[_fOtp],
                onOtpChanged: (_) => _clearError(_fOtp),
                submitLabel: 'Reset password',
                onSubmit: _reset,
                onResend: _resend,
                onChangeDetails: _stepBack,
              ),
          },
        ],
      ),
    );
  }

  Widget _buildIdentify() {
    return Form(
      key: _identifyKey,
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
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
            decoration: InputDecoration(
              labelText: tr('Username or email'),
              prefixIcon: const Icon(Icons.person_outline),
            ),
            validator: Validators.identifier,
            forceErrorText: _errors[_fIdentifier],
            onChanged: (_) => _clearError(_fIdentifier),
            onFieldSubmitted: (_) => _findAccount(),
          ),
          const SizedBox(height: 24),
          BrandButton(label: tr('Continue'), loading: _submitting, onPressed: _findAccount),
        ],
      ),
    );
  }

  Widget _buildDetails() {
    final dial = _dialCode;
    return Form(
      key: _detailsKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errors.general != null) ...[
              ErrorBanner(message: _errors.general!),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _phone,
              enabled: !_submitting,
              autofocus: true,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(15),
              ],
              decoration: InputDecoration(
                labelText: dial != null ? 'Mobile number' : 'Mobile number with country code',
                prefixIcon: const Icon(Icons.phone_outlined),
                prefixText: dial != null ? '$dial ' : '+',
              ),
              // Without a known dial code we can only check the E.164 length.
              validator: (v) => dial != null
                  ? Validators.mobile(v, dial)
                  : Validators.mobile(v, '+'),
              forceErrorText: _errors[_fPhone],
              onChanged: (_) => _clearError(_fPhone),
            ),
            const SizedBox(height: 16),
            PasswordField(
              controller: _password,
              enabled: !_submitting,
              label: tr('New password'),
              autofillHints: const [AutofillHints.newPassword],
              validator: Validators.strongPassword,
              forceErrorText: _errors[_fPassword],
              onChanged: (_) => _clearError(_fPassword),
            ),
            ValueListenableBuilder(
              valueListenable: _password,
              builder: (_, value, _) => PasswordChecklist(password: value.text),
            ),
            const SizedBox(height: 16),
            PasswordField(
              controller: _confirm,
              enabled: !_submitting,
              label: tr('Confirm new password'),
              autofillHints: const [AutofillHints.newPassword],
              validator: (v) => Validators.confirmPassword(v, _password.text),
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _sendCode(),
            ),
            const SizedBox(height: 24),
            BrandButton(label: tr('Send code'), loading: _submitting, onPressed: _sendCode),
          ],
        ),
      ),
    );
  }
}
