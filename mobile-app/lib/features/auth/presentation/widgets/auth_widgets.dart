import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/brand_button.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../domain/entities/auth_entities.dart';

/// 6-digit one-time code shown as separate boxes. One invisible text field
/// takes the input underneath, so typing, paste and SMS autofill
/// ([AutofillHints.oneTimeCode]) all work as with a normal field.
class OtpField extends StatefulWidget {
  const OtpField({
    super.key,
    required this.controller,
    this.forceErrorText,
    this.onChanged,
    this.onCompleted,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String? forceErrorText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onCompleted;
  final bool enabled;

  @override
  State<OtpField> createState() => _OtpFieldState();
}

class _OtpFieldState extends State<OtpField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const length = AppConstants.otpLength;

    return FormField<String>(
      validator: (_) => Validators.otp(widget.controller.text),
      forceErrorText: widget.forceErrorText,
      builder: (field) {
        final hasError = field.errorText != null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              label: tr('Verification code'),
              child: Stack(
                children: [
                  ListenableBuilder(
                    listenable: Listenable.merge([widget.controller, _focus]),
                    builder: (context, _) {
                      final code = widget.controller.text;
                      return Row(
                        children: [
                          for (var i = 0; i < length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                              child: _OtpBox(
                                digit: i < code.length ? code[i] : null,
                                active: _focus.hasFocus &&
                                    (i == code.length || (i == length - 1 && code.length == length)),
                                error: hasError,
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                  // Invisible input covering the boxes: taps focus it.
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0,
                      child: TextField(
                        controller: widget.controller,
                        focusNode: _focus,
                        enabled: widget.enabled,
                        autofocus: true,
                        showCursor: false,
                        enableInteractiveSelection: false,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(length),
                        ],
                        decoration: const InputDecoration.collapsed(hintText: null, filled: false),
                        onChanged: (v) {
                          field.didChange(v);
                          widget.onChanged?.call(v);
                          if (v.length == length) widget.onCompleted?.call();
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (hasError) ...[
              const SizedBox(height: 8),
              Text(
                field.errorText!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// One digit box of [OtpField].
class _OtpBox extends StatelessWidget {
  const _OtpBox({required this.digit, required this.active, required this.error});

  final String? digit;
  final bool active;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final filled = digit != null;
    final borderColor = error
        ? scheme.error
        : active
            ? AppColors.primaryDark
            : filled
                ? scheme.outline
                : Colors.transparent;
    return AspectRatio(
      aspectRatio: 0.86,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active || filled ? scheme.surface : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor, width: active ? 2 : 1.2),
          boxShadow: active
              ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 12, spreadRadius: 1)]
              : null,
        ),
        child: filled
            ? Text(digit!, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))
            : active
                // Static caret marking the next box.
                ? Container(width: 2, height: 22, color: AppColors.primaryDarker)
                : null,
      ),
    );
  }
}

/// Live checklist of the strong-password rules.
class PasswordChecklist extends StatelessWidget {
  const PasswordChecklist({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 4),
      child: Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          for (final rule in Validators.passwordRules(password))
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  rule.satisfied ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 16,
                  color: rule.satisfied ? AppColors.success : muted,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    rule.label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Shows the OTP the backend returned as `devOtp` (dev / no SMS provider).
class DevOtpNotice extends StatelessWidget {
  const DevOtpNotice({super.key, required this.otp});

  final String otp;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: InfoBanner(
          icon: Icons.developer_mode,
          message: tr('Development code: $otp\n'
              '(Shown because the server has no SMS provider or runs in dev mode.)'),
        ),
      );
}

/// Searchable country bottom sheet; returns the pick or null.
Future<Country?> showCountryPicker(BuildContext context, List<Country> countries) =>
    showModalBottomSheet<Country>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _CountrySheet(countries: countries),
    );

class _CountrySheet extends StatefulWidget {
  const _CountrySheet({required this.countries});

  final List<Country> countries;

  @override
  State<_CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends State<_CountrySheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final results = q.isEmpty
        ? widget.countries
        : widget.countries
            .where((c) =>
                c.name.toLowerCase().contains(q) ||
                c.dialCode.contains(q) ||
                c.iso2.toLowerCase() == q)
            .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: tr('Search country or code'),
                  prefixIcon: const Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? Center(child: Text(tr('No matching country')))
                  : ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (context, i) {
                        final c = results[i];
                        return ListTile(
                          leading: Text(c.flagEmoji, style: const TextStyle(fontSize: 24)),
                          title: Text(c.name),
                          trailing: Text(c.dialCode),
                          onTap: () => Navigator.pop(context, c),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The "enter the code we sent" step shared by registration and password
/// reset: code field, expiry countdown, resend cooldown, dev-code notice.
class OtpStep extends StatefulWidget {
  const OtpStep({
    super.key,
    required this.formKey,
    required this.controller,
    required this.sentTo,
    required this.expiresAt,
    required this.resendAvailableAt,
    required this.submitLabel,
    required this.onSubmit,
    required this.onResend,
    required this.onChangeDetails,
    this.devOtp,
    this.generalError,
    this.otpError,
    this.onOtpChanged,
    this.submitting = false,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController controller;
  final String sentTo;
  final DateTime expiresAt;
  final DateTime resendAvailableAt;
  final String submitLabel;
  final VoidCallback onSubmit;
  final VoidCallback onResend;
  final VoidCallback onChangeDetails;
  final String? devOtp;
  final String? generalError;
  final String? otpError;
  final ValueChanged<String>? onOtpChanged;
  final bool submitting;

  @override
  State<OtpStep> createState() => _OtpStepState();
}

class _OtpStepState extends State<OtpStep> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final expiresIn = widget.expiresAt.difference(now);
    final resendIn = widget.resendAvailableAt.difference(now);
    final expired = expiresIn.isNegative;
    final canResend = resendIn.isNegative && !widget.submitting;

    final muted = theme.colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Where the code went, with a quick way to fix a wrong number.
        Container(
          padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(children: [
            const Icon(Icons.sms_rounded, size: 20, color: AppColors.primaryDarker),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Code sent to'), style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                  Text(
                    widget.sentTo,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: widget.submitting ? null : widget.onChangeDetails,
              child: Text(tr('Edit')),
            ),
          ]),
        ),
        const SizedBox(height: 24),
        if (widget.devOtp != null) DevOtpNotice(otp: widget.devOtp!),
        if (widget.generalError != null) ...[
          ErrorBanner(message: widget.generalError!),
          const SizedBox(height: 16),
        ],
        Form(
          key: widget.formKey,
          child: OtpField(
            controller: widget.controller,
            enabled: !widget.submitting,
            forceErrorText: widget.otpError,
            onChanged: widget.onOtpChanged,
            onCompleted: expired ? null : widget.onSubmit,
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: expired ? theme.colorScheme.errorContainer : theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(
                Icons.timer_outlined,
                size: 16,
                color: expired ? theme.colorScheme.onErrorContainer : muted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  expired ? 'This code has expired. Request a new one.' : 'Code expires in ${expiresIn.mmss}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: expired ? theme.colorScheme.onErrorContainer : muted,
                  ),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 28),
        BrandButton(
          label: widget.submitLabel,
          loading: widget.submitting,
          onPressed: expired ? null : widget.onSubmit,
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(tr("Didn't receive the code?"), style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
            TextButton(
              onPressed: canResend ? widget.onResend : null,
              child: Text(
                resendIn.isNegative ? 'Resend code' : 'Resend code in ${resendIn.inSeconds + 1}s',
              ),
            ),
          ],
        ),
      ],
    );
  }
}
