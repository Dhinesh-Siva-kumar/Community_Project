/// App-wide constants. Values that mirror the backend are noted with the
/// backend setting they must stay in sync with.
abstract final class AppConstants {
  static const appName = 'Tamilya';
  static const tagline = 'Your Digital Home for the Global Tamil Community.';

  /// Matches `OTP_RESEND_COOLDOWN_SECONDS` (backend `.env`, default 30).
  static const otpResendCooldown = Duration(seconds: 30);

  /// Matches `OTP_EXPIRES_MINUTES` (backend `.env`, default 5).
  static const otpLifetime = Duration(minutes: 5);

  static const otpLength = 6;

  /// Country pre-selected on the register form (same default as the web app).
  static const defaultCountryName = 'India';

  /// Widest a form column grows on large phones / tablets.
  static const maxContentWidth = 480.0;
}
