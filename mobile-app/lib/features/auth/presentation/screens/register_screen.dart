import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/brand_button.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../../../core/widgets/legal_links.dart';
import '../../../../core/widgets/password_field.dart';
import '../../data/google_auth_service.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/auth_entities.dart';
import '../../domain/entities/heard_about.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/google/google_auth_button.dart';
import '../widgets/server_errors.dart';

enum _Step { country, details, otp }

/// Three simple steps (same API calls as the web app):
///   1. country      — sets the phone dial code; Google sign-up starts here too
///   2. details      — About you · Contact · Password → `POST /send-otp`
///   3. OTP          → `POST /verify-otp` → `POST /auth/register`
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
  static const _fOtp = 'otp';

  static const _codeToField = {'USERNAME_ALREADY_TAKEN': _fUserName, 'MOBILE_NUMBER_ALREADY_REGISTERED': _fPhone};

  final _formKey = GlobalKey<FormState>();
  final _otpFormKey = GlobalKey<FormState>();
  final _displayName = TextEditingController();
  final _userName = TextEditingController();
  final _mobile = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _otp = TextEditingController();

  _Step _step = _Step.country;
  Country? _country;
  String? _heardAbout;
  bool _submitting = false;
  bool _acceptedTerms = false;
  ServerErrors _errors = ServerErrors.none;

  // OTP step
  String? _sentTo;
  String? _devOtp;
  DateTime? _otpExpiresAt;
  DateTime? _resendAvailableAt;

  @override
  void dispose() {
    for (final c in [_displayName, _userName, _mobile, _password, _confirm, _otp]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _fullPhone => '${_country!.dialCode}${Validators.digitsOnly(_mobile.text)}';

  /// Rebuilds only when there is an error to clear, so typing doesn't
  /// re-layout the whole page on every keystroke.
  void _clearError(String field) {
    if (_errors[field] != null) setState(() => _errors = _errors.without(field));
  }

  /// The device's region if we have it, else [AppConstants.defaultCountryName].
  Country? _defaultCountry(List<Country> list) {
    final region = WidgetsBinding.instance.platformDispatcher.locale.countryCode?.toUpperCase();
    return list.where((c) => region != null && c.iso2.toUpperCase() == region).firstOrNull ??
        list.where((c) => c.name == AppConstants.defaultCountryName).firstOrNull;
  }

  void _goTo(_Step step) => setState(() {
    _step = step;
    _devOtp = step == _Step.otp ? _devOtp : null;
  });

  void _back() {
    if (_submitting) return;
    switch (_step) {
      case _Step.country:
        context.pop();
      case _Step.details:
        _goTo(_Step.country);
      case _Step.otp:
        _goTo(_Step.details);
    }
  }

  // ── Step 2: details → send OTP ─────────────────────────────────────────────

  Future<void> _submitDetails() async {
    if (_submitting) return;
    setState(() => _errors = ServerErrors.none);
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() => _submitting = true);
    final repo = ref.read(authRepositoryProvider);
    try {
      if (await repo.isUsernameTaken(_userName.text.trim())) {
        setState(() => _errors = const ServerErrors(fields: {_fUserName: 'Username already taken'}));
        return;
      }
      final phone = _fullPhone;
      final dispatch = await repo.sendRegistrationOtp(phone);
      _enterOtpStep(phone, dispatch);
    } on ApiException catch (e) {
      if (mounted) setState(() => _errors = ServerErrors.from(e, codeToField: _codeToField));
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

  void _backToDetails({String? error}) {
    setState(() {
      _step = _Step.details;
      _devOtp = null;
      if (error != null) _errors = ServerErrors(general: error);
    });
  }

  // ── Step 3: verify OTP → register ──────────────────────────────────────────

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
        _backToDetails(error: 'Too many incorrect attempts. Please request a new code.');
      } else if (e.isNetworkError || (e.statusCode ?? 0) >= 429) {
        setState(() => _errors = ServerErrors(general: e.message));
      } else {
        setState(() => _errors = ServerErrors(fields: {_fOtp: e.message}));
      }
      return;
    }

    try {
      await ref
          .read(authControllerProvider.notifier)
          .register(
            RegistrationData(
              userName: _userName.text.trim(),
              displayName: _displayName.text.trim(),
              phoneNo: phone,
              password: _password.text,
              countryId: _country!.id,
              heardAbout: _heardAbout,
            ),
          );
      messenger.showSnackBar(SnackBar(content: Text(tr('Welcome to Tamilya! Your account is ready.'))));
      // The router redirects to Home once the auth state changes.
    } on ApiException catch (e) {
      if (!mounted) return;
      // Field problems live on the details form — go back there to show them.
      _backToDetails();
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
      canPop: _step == _Step.country && !_submitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AuthScaffold(
        title: switch (_step) {
          _Step.country => tr('Where do you live?'),
          _Step.details => tr('Create account'),
          _Step.otp => tr('Verify your number'),
        },
        subtitle: switch (_step) {
          _Step.country => tr("We'll connect you with Tamils near you and set your phone code."),
          _Step.details => tr('Tell us a little about you.'),
          _Step.otp => tr('Enter the 6-digit code we sent to your phone.'),
        },
        onBack: _submitting ? null : _back,
        step: _step.index + 1,
        steps: _Step.values.length,
        children: switch (_step) {
          _Step.country => _buildCountryStep(),
          _Step.details => [_buildDetailsStep()],
          _Step.otp => [_buildOtpStep()],
        },
      ),
    );
  }

  // Step 1 ─────────────────────────────────────────────────────────────────

  List<Widget> _buildCountryStep() {
    final countries = ref.watch(countriesProvider);
    return [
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
          _country ??= _defaultCountry(list);
          return [
            _CountryPicker(
              countries: list,
              selected: _country,
              onSelected: (c) => setState(() {
                _country = c;
                _errors = _errors.without(_fCountry).without(_fPhone);
              }),
            ),
            const SizedBox(height: 24),
            BrandButton(
              label: tr('Continue'),
              icon: Icons.arrow_forward_rounded,
              onPressed: _country == null ? null : () => _goTo(_Step.details),
            ),
            if (ref.watch(googleAuthServiceProvider).isEnabled) ...[
              const SizedBox(height: 20),
              AuthDivider(label: tr('or')),
              const SizedBox(height: 20),
              GoogleAuthButton(countryId: _country?.id, enabled: _country != null, label: tr('Sign up with Google')),
              const SizedBox(height: 8),
              LegalLinksText(prefix: tr('By continuing you agree to the'), textAlign: TextAlign.center),
            ],
            const SizedBox(height: 16),
            AuthSwitchLink(
              question: tr('Already have an account?'),
              action: tr('Login'),
              onPressed: _submitting ? null : () => context.pushReplacement(AppRoutes.login),
            ),
          ];
        },
      ),
    ];
  }

  // Step 2 ─────────────────────────────────────────────────────────────────

  Widget _buildDetailsStep() {
    final enabled = !_submitting;
    final country = _country!;
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errors.general != null) ...[ErrorBanner(message: _errors.general!), const SizedBox(height: 16)],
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
                hintText: tr('e.g. Kavin Raj'),
                prefixIcon: const Icon(Icons.badge_outlined),
              ),
              validator: Validators.displayName,
              forceErrorText: _errors[_fDisplayName],
              onChanged: (_) => _clearError(_fDisplayName),
            ),
            const SizedBox(height: 14),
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
                hintText: tr('e.g. kavin_raj'),
                prefixIcon: const Icon(Icons.alternate_email),
                helperText: tr('3–20 letters, numbers or underscores'),
              ),
              validator: Validators.username,
              forceErrorText: _errors[_fUserName],
              onChanged: (_) => _clearError(_fUserName),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _mobile,
              enabled: enabled,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(15)],
              decoration: InputDecoration(
                labelText: tr('Mobile number'),
                prefixIcon: _DialCodeChip(country: country, onTap: enabled ? () => _goTo(_Step.country) : null),
                helperText: tr("We'll send a verification code to this number"),
              ),
              validator: (v) => Validators.mobile(v, country.dialCode),
              forceErrorText: _errors[_fPhone] ?? _errors[_fCountry],
              onChanged: (_) => _clearError(_fPhone),
            ),
            const SizedBox(height: 14),
            PasswordField(
              controller: _password,
              enabled: enabled,
              autofillHints: const [AutofillHints.newPassword],
              validator: Validators.strongPassword,
              forceErrorText: _errors[_fPassword],
              onChanged: (_) => _clearError(_fPassword),
            ),
            ValueListenableBuilder(
              valueListenable: _password,
              builder: (_, value, _) => PasswordChecklist(password: value.text),
            ),
            const SizedBox(height: 14),
            PasswordField(
              controller: _confirm,
              enabled: enabled,
              label: tr('Confirm password'),
              autofillHints: const [AutofillHints.newPassword],
              validator: (v) => Validators.confirmPassword(v, _password.text),
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submitDetails(),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _heardAbout,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: tr('How did you hear about Tamilya?'),
                prefixIcon: const Icon(Icons.campaign_outlined),
              ),
              hint: Text(tr('Select an option')),
              items: [
                for (final o in heardAboutOptions) DropdownMenuItem(value: o.code, child: Text(tr(o.label))),
              ],
              onChanged: enabled ? (v) => setState(() => _heardAbout = v) : null,
              validator: (v) => v == null ? tr('Please tell us how you heard about Tamilya.') : null,
            ),
            const SizedBox(height: 12),
            TermsConsentField(
              value: _acceptedTerms,
              enabled: enabled,
              onChanged: (v) => setState(() => _acceptedTerms = v),
            ),
            const SizedBox(height: 12),
            BrandButton(
              label: tr('Send code'),
              icon: Icons.arrow_forward_rounded,
              loading: _submitting,
              onPressed: _submitDetails,
            ),
            const SizedBox(height: 16),
            TrustNote(text: tr('Your number is only used to verify your account.')),
          ],
        ),
      ),
    );
  }

  // Step 3 ─────────────────────────────────────────────────────────────────

  Widget _buildOtpStep() => OtpStep(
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
    onChangeDetails: _backToDetails,
  );
}

/// The chosen country as one large card (tap to search every country) and
/// a single swipeable row of popular diaspora countries.
class _CountryPicker extends StatelessWidget {
  const _CountryPicker({required this.countries, required this.selected, required this.onSelected});

  final List<Country> countries;
  final Country? selected;
  final ValueChanged<Country> onSelected;

  /// Where most Tamils live outside Tamil Nadu, in display order.
  static const _popular = ['IN', 'LK', 'SG', 'MY', 'GB', 'CA', 'US', 'AU', 'AE', 'FR'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final picked = selected;
    final popular = [for (final iso in _popular) ?countries.where((c) => c.iso2.toUpperCase() == iso).firstOrNull];

    Future<void> search() async {
      final c = await showCountryPicker(context, countries);
      if (c != null) onSelected(c);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: picked != null ? AppColors.primaryLight : scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: picked != null ? AppColors.primaryDark : scheme.outline, width: 1.6),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: search,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
              child: Row(
                children: [
                  if (picked != null)
                    _Flag(country: picked, size: 46)
                  else
                    const Icon(Icons.public_rounded, size: 32, color: AppColors.primaryDarker),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          picked?.name ?? tr('Choose your country'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        if (picked != null)
                          Text(
                            '${tr('Phone code')} ${picked.dialCode}',
                            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: ShapeDecoration(color: scheme.surface, shape: const StadiumBorder()),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.search_rounded, size: 16, color: AppColors.amber700),
                        const SizedBox(width: 4),
                        Text(
                          tr('Change'),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: AppColors.amber700,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (popular.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            tr('Popular countries'),
            style: theme.textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: popular.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final c = popular[i];
                final active = c == picked;
                return Material(
                  color: active ? AppColors.primaryLight : scheme.surface,
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: active ? AppColors.primaryDark : scheme.outlineVariant,
                      width: active ? 1.6 : 1.2,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onSelected(c),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (c.flagEmoji.isNotEmpty) ...[
                            Text(c.flagEmoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 16)),
                            const SizedBox(width: 6),
                          ],
                          Text(c.name, style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// Flag emoji in a soft circle (ISO code when the emoji is missing).
class _Flag extends StatelessWidget {
  const _Flag({required this.country, this.size = 34});

  final Country country;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainer, shape: BoxShape.circle),
    child: Text(
      country.flagEmoji.isNotEmpty ? country.flagEmoji : country.iso2,
      textScaler: TextScaler.noScaling,
      style: TextStyle(fontSize: size * (country.flagEmoji.isNotEmpty ? 0.55 : 0.32), fontWeight: FontWeight.w700),
    ),
  );
}

/// Mobile-field prefix: the chosen country's flag + dial code; tap to change.
class _DialCodeChip extends StatelessWidget {
  const _DialCodeChip({required this.country, this.onTap});

  final Country country;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 8, right: 8),
      child: Material(
        color: AppColors.primary.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (country.flagEmoji.isNotEmpty) ...[
                  Text(country.flagEmoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 4),
                ],
                Text(
                  country.dialCode,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: AppColors.amber900),
                ),
                const Icon(Icons.expand_more_rounded, size: 16, color: AppColors.amber900),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget? _noCounter(
  BuildContext context, {
  required int currentLength,
  required bool isFocused,
  required int? maxLength,
}) => null;
