/// Country-specific mobile-number rules — a straight port of the web app's
/// `frontend/src/app/shared/utils/phone/phone-rules.ts`. Keep the two in sync.
class PhoneRule {
  const PhoneRule({
    required this.minLen,
    required this.maxLen,
    required this.pattern,
    required this.hint,
  });

  final int minLen;
  final int maxLen;

  /// Must match the digits-only number (without the dial code).
  final RegExp? pattern;

  /// Human-readable description used in error messages.
  final String hint;

  bool matches(String digits) =>
      digits.length >= minLen &&
      digits.length <= maxLen &&
      (pattern?.hasMatch(digits) ?? true);
}

const _fallback = PhoneRule(
  minLen: 5,
  maxLen: 15,
  pattern: null,
  hint: '5–15 digits',
);

final Map<String, PhoneRule> _rules = {
  '+91': PhoneRule(minLen: 10, maxLen: 10, pattern: RegExp(r'^[6-9]\d{9}$'), hint: '10 digits starting with 6–9 (India)'),
  '+1': PhoneRule(minLen: 10, maxLen: 10, pattern: RegExp(r'^\d{10}$'), hint: '10 digits (US / Canada)'),
  '+44': PhoneRule(minLen: 10, maxLen: 11, pattern: RegExp(r'^7\d{9}$'), hint: '10 digits starting with 7 (UK mobile)'),
  '+61': PhoneRule(minLen: 9, maxLen: 9, pattern: RegExp(r'^[4]\d{8}$'), hint: '9 digits starting with 4 (Australia)'),
  '+971': PhoneRule(minLen: 9, maxLen: 9, pattern: RegExp(r'^[5]\d{8}$'), hint: '9 digits starting with 5 (UAE)'),
  '+234': PhoneRule(minLen: 10, maxLen: 11, pattern: RegExp(r'^[7-9]\d{9,10}$'), hint: '10–11 digits starting with 7–9 (Nigeria)'),
  '+254': PhoneRule(minLen: 9, maxLen: 9, pattern: RegExp(r'^[7]\d{8}$'), hint: '9 digits starting with 7 (Kenya)'),
  '+27': PhoneRule(minLen: 9, maxLen: 9, pattern: RegExp(r'^[6-8]\d{8}$'), hint: '9 digits starting with 6–8 (South Africa)'),
  '+49': PhoneRule(minLen: 10, maxLen: 12, pattern: RegExp(r'^\d{10,12}$'), hint: '10–12 digits (Germany)'),
  '+33': PhoneRule(minLen: 9, maxLen: 9, pattern: RegExp(r'^[6-7]\d{8}$'), hint: '9 digits starting with 6–7 (France)'),
};

PhoneRule phoneRuleFor(String dialCode) => _rules[dialCode] ?? _fallback;
