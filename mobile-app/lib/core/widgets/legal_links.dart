import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../config/app_config.dart';
import '../utils/launcher.dart';

/// Public web pages the store listings link to (served by the web app on the
/// API's origin): `privacy`, `terms` or `account-deletion`.
Uri legalUri(String apiBaseUrl, String page) {
  final origin = apiBaseUrl.endsWith('/api') ? apiBaseUrl.substring(0, apiBaseUrl.length - 4) : apiBaseUrl;
  return Uri.parse('$origin/$page');
}

/// "I agree to the Terms of Use and Privacy Policy" — required before an
/// account is created (App Store 1.2 / Play UGC policy: users must accept
/// terms that forbid objectionable content).
class TermsConsentField extends ConsumerWidget {
  const TermsConsentField({super.key, required this.value, required this.onChanged, this.enabled = true});

  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FormField<bool>(
      initialValue: value,
      validator: (_) => value ? null : tr('Please accept the Terms of Use and Privacy Policy'),
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: value,
                onChanged: enabled
                    ? (v) {
                        onChanged(v ?? false);
                        field.didChange(v ?? false);
                      }
                    : null,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: LegalLinksText(prefix: tr('I agree to the')),
                ),
              ),
            ],
          ),
          if (field.hasError)
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text(field.errorText!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

/// "`prefix` Terms of Use and Privacy Policy." with both as tappable links.
class LegalLinksText extends ConsumerWidget {
  const LegalLinksText({super.key, required this.prefix, this.textAlign = TextAlign.start});

  final String prefix;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final base = ref.watch(appConfigProvider).apiBaseUrl;
    final theme = Theme.of(context);
    final link = TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w600);
    TapGestureRecognizer open(String page) =>
        TapGestureRecognizer()..onTap = () => openExternal(context, legalUri(base, page));
    return Text.rich(
      TextSpan(
        style: theme.textTheme.bodySmall,
        children: [
          TextSpan(text: '$prefix '),
          TextSpan(text: tr('Terms of Use'), style: link, recognizer: open('terms')),
          TextSpan(text: ' ${tr('and')} '),
          TextSpan(text: tr('Privacy Policy'), style: link, recognizer: open('privacy')),
          const TextSpan(text: '.'),
        ],
      ),
      textAlign: textAlign,
    );
  }
}
