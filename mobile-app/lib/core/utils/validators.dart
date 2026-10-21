import 'phone_rules.dart';

/// Form validators mirroring the backend's Zod DTOs (backend
/// `modules/auth/auth.dto.ts`) plus the stricter rules the web app's forms
/// add on top. Each returns an error message, or null when valid.
///
/// Tamil letters (U+0B80–U+0BFF) are accepted wherever the web app accepts
/// them; Tamil is unicameral so a Tamil letter counts as both upper- and
/// lower-case for the password rules (same as the backend).
abstract final class Validators {
  static const _tamil = r'\u0B80-\u0BFF';

  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _loginUsername = RegExp('^[a-zA-Z0-9._\\-$_tamil]+\$');
  static final _username = RegExp('^[a-zA-Z0-9_$_tamil]+\$');
  static final _displayName = RegExp("^[A-Za-z$_tamil][A-Za-z$_tamil '\\-]*\$");
  static final _upper = RegExp('[A-Z$_tamil]');
  static final _lower = RegExp('[a-z$_tamil]');
  static final _digit = RegExp('[0-9]');
  static final _special = RegExp('[^A-Za-z0-9$_tamil]');
  static final _otp = RegExp(r'^\d{6}$');
  static final _nonDigit = RegExp(r'\D');

  static String? required(String? value, [String field = 'This field']) =>
      (value == null || value.trim().isEmpty) ? '$field is required' : null;

  /// Login / forgot-password identifier: a username or an email.
  static String? identifier(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Username or email is required';
    if (_email.hasMatch(v) || _loginUsername.hasMatch(v)) return null;
    return 'Enter a valid username or email';
  }

  /// Login password: the web form requires at least 6 characters.
  static String? loginPassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password is required';
    if (v.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  static String? username(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Username is required';
    if (v.length < 3) return 'Username must be at least 3 characters';
    if (v.length > 20) return 'Username must not exceed 20 characters';
    if (!_username.hasMatch(v)) {
      return 'Only letters, numbers and underscores are allowed';
    }
    return null;
  }

  static String? displayName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Display name is required';
    if (v.length < 3) return 'Display name must be at least 3 characters';
    if (v.length > 50) return 'Display name must not exceed 50 characters';
    if (!_displayName.hasMatch(v)) {
      return 'Use letters, spaces, apostrophes or hyphens, starting with a letter';
    }
    return null;
  }

  /// Optional email (register).
  static String? optionalEmail(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return null;
    return _email.hasMatch(v) ? null : 'Enter a valid email address';
  }

  /// Individual strong-password rules, for the live checklist.
  static List<PasswordRule> passwordRules(String value) => [
        PasswordRule('8–64 characters', value.length >= 8 && value.length <= 64),
        PasswordRule('An uppercase letter', _upper.hasMatch(value)),
        PasswordRule('A lowercase letter', _lower.hasMatch(value)),
        PasswordRule('A number', _digit.hasMatch(value)),
        PasswordRule('A special character', _special.hasMatch(value)),
      ];

  /// Register / reset password — same rules as backend `RegisterDto.password`.
  static String? strongPassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password is required';
    if (v.length < 8) return 'Password must be at least 8 characters';
    if (v.length > 64) return 'Password must not exceed 64 characters';
    if (!_upper.hasMatch(v)) return 'Password must contain at least one uppercase letter';
    if (!_lower.hasMatch(v)) return 'Password must contain at least one lowercase letter';
    if (!_digit.hasMatch(v)) return 'Password must contain at least one number';
    if (!_special.hasMatch(v)) return 'Password must contain at least one special character';
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Please confirm your password';
    return value == password ? null : 'Passwords do not match';
  }

  /// Mobile number without dial code, checked against the country's rule.
  static String? mobile(String? value, String? dialCode) {
    final digits = digitsOnly(value ?? '');
    if (digits.isEmpty) return 'Mobile number is required';
    if (digits.length > 15) return 'Mobile number is too long';
    if (dialCode == null || dialCode.isEmpty) return 'Select your country first';
    final rule = phoneRuleFor(dialCode);
    return rule.matches(digits) ? null : 'Enter ${rule.hint}';
  }

  static String? otp(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter the 6-digit code';
    return _otp.hasMatch(v) ? null : 'The code must be 6 digits';
  }

  static String digitsOnly(String value) => value.replaceAll(_nonDigit, '');
}

class PasswordRule {
  const PasswordRule(this.label, this.satisfied);
  final String label;
  final bool satisfied;
}
