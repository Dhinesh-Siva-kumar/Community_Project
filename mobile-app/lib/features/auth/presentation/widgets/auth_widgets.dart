import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/feedback_widgets.dart';
import '../../../../core/widgets/form_scaffold.dart';
import '../../../../core/widgets/loading_button.dart';
import '../../domain/entities/auth_entities.dart';

/// 6-digit one-time-code field with SMS autofill hints.
class OtpField extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      autofocus: true,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(AppConstants.otpLength),
      ],
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(letterSpacing: 12),
      decoration: InputDecoration(hintText: tr('••••••'), labelText: tr('Verification code')),
      validator: Validators.otp,
      forceErrorText: forceErrorText,
      textInputAction: TextInputAction.done,
      onChanged: (v) {
        onChanged?.call(v);
        if (v.length == AppConstants.otpLength) onCompleted?.call();
      },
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

/// Read-only field that opens a searchable country sheet.
class CountryPickerField extends StatelessWidget {
  const CountryPickerField({
    super.key,
    required this.countries,
    required this.selected,
    required this.onSelected,
    this.forceErrorText,
    this.enabled = true,
  });

  final List<Country> countries;
  final Country? selected;
  final ValueChanged<Country> onSelected;
  final String? forceErrorText;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return FormField<Country>(
      initialValue: selected,
      validator: (_) => selected == null ? 'Country is required' : null,
      forceErrorText: forceErrorText,
      builder: (field) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: !enabled
            ? null
            : () async {
                final picked = await showModalBottomSheet<Country>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  showDragHandle: true,
                  builder: (_) => _CountrySheet(countries: countries),
                );
                if (picked != null) {
                  onSelected(picked);
                  field.didChange(picked);
                }
              },
        child: InputDecorator(
          isEmpty: selected == null,
          decoration: InputDecoration(
            labelText: tr('Country'),
            prefixIcon: const Icon(Icons.public),
            suffixIcon: const Icon(Icons.arrow_drop_down),
            errorText: field.errorText,
            enabled: enabled,
          ),
          child: selected == null
              ? null
              : Text(
                  tr('${selected!.flagEmoji} ${selected!.name} (${selected!.dialCode})'),
                  overflow: TextOverflow.ellipsis,
                ),
        ),
      ),
    );
  }
}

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
    this.title = 'Verify your number',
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
  final String title;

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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormHeader(
          title: widget.title,
          subtitle: tr('Enter the 6-digit code we sent to ${widget.sentTo}.'),
        ),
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
        const SizedBox(height: 12),
        Text(
          expired
              ? 'This code has expired. Request a new one.'
              : 'Code expires in ${expiresIn.mmss}',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: expired ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        LoadingButton(
          label: widget.submitLabel,
          loading: widget.submitting,
          onPressed: expired ? null : widget.onSubmit,
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: canResend ? widget.onResend : null,
          child: Text(
            resendIn.isNegative ? 'Resend code' : 'Resend code in ${resendIn.inSeconds + 1}s',
          ),
        ),
        TextButton(
          onPressed: widget.submitting ? null : widget.onChangeDetails,
          child: Text(tr('Change details')),
        ),
      ],
    );
  }
}
