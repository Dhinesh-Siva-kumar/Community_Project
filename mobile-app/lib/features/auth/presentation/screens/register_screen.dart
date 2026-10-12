import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../../../core/widgets/form_scaffold.dart';
import '../../../../core/widgets/loading_button.dart';
import '../../../../core/widgets/password_field.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/auth_entities.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/server_errors.dart';

enum _Step { form, otp }

/// Same flow as the web app:
///   1. details form → `POST /send-otp` (mobile must not be registered yet)
///   2. OTP          → `POST /verify-otp` → `POST /auth/register`
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  // Backend field names (RegisterDto) — used to route server errors.
  static const _fUserName = 'user_name';
  static const _fDisplayName = 'display_name';
  static const _fPhone = 'phone_no';
  static const _fPassword = 'password';
  static const _fCountry = 'country_id';
  static const _fEmail = 'email';
  static const _fOtp = 'otp';

  static const _codeToField = {
    'USERNAME_ALREADY_TAKEN': _fUserName,
    'EMAIL_ALREADY_REGISTERED': _fEmail,
    'MOBILE_NUMBER_ALREADY_REGISTERED': _fPhone,
  };

  final _formKey = GlobalKey<FormState>();
  final _otpFormKey = GlobalKey<FormState>();
  final _displayName = TextEditingController();
  final _userName = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _otp = TextEditingController();

  _Step _step = _Step.form;
  Country? _country;
  bool _submitting = false;
  ServerErrors _errors = ServerErrors.none;

  // OTP step
  String? _sentTo;
  String? _devOtp;
  DateTime? _otpExpiresAt;
  DateTime? _resendAvailableAt;

  @override
  void dispose() {
    for (final c in [_displayName, _userName, _mobile, _email, _password, _confirm, _otp]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _fullPhone => '${_country!.dialCode}${Validators.digitsOnly(_mobile.text)}';

  void _clearError(String field) => setState(() => _errors = _errors.without(field));

  // ── Step 1: details → send OTP ─────────────────────────────────────────────

  Future<void> _submitForm() async {
    if (_submitting) return;
    setState(() => _errors = ServerErrors.none);
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() => _submitting = true);
    final repo = ref.read(authRepositoryProvider);
    try {
      if (await repo.isUsernameTaken(_userName.text.trim())) {
        setState(() => _errors = const ServerErrors(
              fields: {_fUserName: 'Username already taken'},
            ));
        return;
      }
      final phone = _fullPhone;
      final dispatch = await repo.sendRegistrationOtp(phone);
      _enterOtpStep(phone, dispatch);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _errors = ServerErrors.from(e, codeToField: _codeToField));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _enterOtpStep(String phone, OtpDispatch dispatch) {
    final now = DateTime.now();
    setState(() {
      _step = _Step.otp;
      _sentTo = phone;
      _devOtp = dispatch.devOtp;
      _otp.clear();
      _otpExpiresAt = now.add(AppConstants.otpLifetime);
      _resendAvailableAt = now.add(AppConstants.otpResendCooldown);
    });
  }

  void _backToForm({String? error}) {
    setState(() {
      _step = _Step.form;
      _devOtp = null;
      _errors = error != null ? ServerErrors(general: error) : _errors;
    });
  }

  // ── Step 2: verify OTP → register ──────────────────────────────────────────

  Future<void> _verifyAndRegister() async {
    if (_submitting) return;
    setState(() => _errors = ServerErrors.none);
    if (!_otpFormKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() => _submitting = true);
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(authRepositoryProvider);
    final phone = _sentTo!;

    try {
      await repo.verifyRegistrationOtp(mobile: phone, otp: _otp.text.trim());
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      if (e.message.toLowerCase().contains('too many')) {
        // The backend discarded the code — start over, like the web app.
        _backToForm(error: 'Too many incorrect attempts. Please request a new code.');
      } else if (e.isNetworkError || (e.statusCode ?? 0) >= 429) {
        setState(() => _errors = ServerErrors(general: e.message));
      } else {
        setState(() => _errors = ServerErrors(fields: {_fOtp: e.message}));
      }
      return;
    }

    try {
      await ref.read(authControllerProvider.notifier).register(
            RegistrationData(
              userName: _userName.text.trim(),
              displayName: _displayName.text.trim(),
              phoneNo: phone,
              password: _password.text,
              countryId: _country!.id,
              email: _email.text.trim(),
            ),
          );
      messenger.showSnackBar(
        SnackBar(content: Text(tr('Welcome to Tamilya! Your account is ready.'))),
      );
      // The router redirects to Home once the auth state changes.
    } on ApiException catch (e) {
      if (!mounted) return;
      // Field problems live on the details form — go back there to show them.
      _backToForm();
      setState(() {
        _submitting = false;
        _errors = ServerErrors.from(e, codeToField: _codeToField);
      });
    } finally {
      if (mounted && _submitting) setState(() => _submitting = false);
    }
  }

  Future<void> _resend() async {
    if (_submitting || _sentTo == null) return;
    setState(() {
      _submitting = true;
      _errors = ServerErrors.none;
    });
    try {
      final dispatch = await ref.read(authRepositoryProvider).sendRegistrationOtp(_sentTo!);
      if (!mounted) return;
      _enterOtpStep(_sentTo!, dispatch);
      context.showSnack(tr('A new code has been sent.'));
    } on ApiException catch (e) {
      if (mounted) setState(() => _errors = ServerErrors(general: e.message));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ── UI ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == _Step.form && !_submitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step == _Step.otp && !_submitting) _backToForm();
      },
      child: FormScaffold(
        onBack: _step == _Step.otp ? (_submitting ? null : _backToForm) : null,
        children: _step == _Step.form ? _buildFormStep() : _buildOtpStep(),
      ),
    );
  }

  List<Widget> _buildFormStep() {
    final countries = ref.watch(countriesProvider);
    return [
      FormHeader(
        title: tr('Create account'),
        subtitle: tr('Fill in your details to get started for free.'),
      ),
      ...countries.when(
        loading: () => const [
          Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
        error: (e, _) => [
          ErrorView(
            message: e is ApiException ? e.message : 'Could not load countries.',
            onRetry: () => ref.invalidate(countriesProvider),
          ),
        ],
        data: (list) {
          _country ??= list.where((c) => c.name == AppConstants.defaultCountryName).firstOrNull;
          return [_buildForm(list)];
        },
      ),
    ];
  }

  Widget _buildForm(List<Country> countries) {
    final enabled = !_submitting;
    return Form(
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
              controller: _displayName,
              enabled: enabled,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              maxLength: 50,
              buildCounter: _noCounter,
              decoration: InputDecoration(
                labelText: tr('Display name'),
                prefixIcon: const Icon(Icons.badge_outlined),
              ),
              validator: Validators.displayName,
              forceErrorText: _errors[_fDisplayName],
              onChanged: (_) => _clearError(_fDisplayName),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _userName,
              enabled: enabled,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newUsername],
              maxLength: 20,
              buildCounter: _noCounter,
              inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
              decoration: InputDecoration(
                labelText: tr('Username'),
                prefixIcon: const Icon(Icons.alternate_email),
                helperText: tr('3–20 letters, numbers or underscores'),
              ),
              validator: Validators.username,
              forceErrorText: _errors[_fUserName],
              onChanged: (_) => _clearError(_fUserName),
            ),
            const SizedBox(height: 16),
            CountryPickerField(
              countries: countries,
              selected: _country,
              enabled: enabled,
              forceErrorText: _errors[_fCountry],
              onSelected: (c) => setState(() {
                _country = c;
                _errors = _errors.without(_fCountry).without(_fPhone);
              }),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _mobile,
              enabled: enabled,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(15),
              ],
              decoration: InputDecoration(
                labelText: tr('Mobile number'),
                prefixIcon: const Icon(Icons.phone_outlined),
                prefixText: _country != null ? '${_country!.dialCode} ' : null,
                helperText: tr("We'll send a verification code to this number"),
              ),
              validator: (v) => Validators.mobile(v, _country?.dialCode),
              forceErrorText: _errors[_fPhone],
              onChanged: (_) => _clearError(_fPhone),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              enabled: enabled,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: InputDecoration(
                labelText: tr('Email (optional)'),
                prefixIcon: const Icon(Icons.mail_outline),
              ),
              validator: Validators.optionalEmail,
              forceErrorText: _errors[_fEmail],
              onChanged: (_) => _clearError(_fEmail),
            ),
            const SizedBox(height: 16),
            PasswordField(
              controller: _password,
              enabled: enabled,
              autofillHints: const [AutofillHints.newPassword],
              validator: Validators.strongPassword,
              forceErrorText: _errors[_fPassword],
              onChanged: (_) => setState(() => _errors = _errors.without(_fPassword)),
            ),
            ValueListenableBuilder(
              valueListenable: _password,
              builder: (_, value, _) => PasswordChecklist(password: value.text),
            ),
            const SizedBox(height: 16),
            PasswordField(
              controller: _confirm,
              enabled: enabled,
              label: tr('Confirm password'),
              autofillHints: const [AutofillHints.newPassword],
              validator: (v) => Validators.confirmPassword(v, _password.text),
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submitForm(),
            ),
            const SizedBox(height: 24),
            LoadingButton(label: tr('Continue'), loading: _submitting, onPressed: _submitForm),
            const SizedBox(height: 24),
            // Wrap, not Row: flows onto two lines on narrow screens / large text.
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(tr('Already have an account?')),
                TextButton(
                  onPressed: _submitting ? null : () => context.pushReplacement(AppRoutes.login),
                  child: Text(tr('Login')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildOtpStep() => [
        OtpStep(
          formKey: _otpFormKey,
          controller: _otp,
          sentTo: _sentTo!,
          devOtp: _devOtp,
          expiresAt: _otpExpiresAt!,
          resendAvailableAt: _resendAvailableAt!,
          submitting: _submitting,
          generalError: _errors.general,
          otpError: _errors[_fOtp],
          onOtpChanged: (_) => _clearError(_fOtp),
          submitLabel: 'Verify & create account',
          onSubmit: _verifyAndRegister,
          onResend: _resend,
          onChangeDetails: _backToForm,
        ),
      ];
}

Widget? _noCounter(
  BuildContext context, {
  required int currentLength,
  required bool isFocused,
  required int? maxLength,
}) =>
    null;
