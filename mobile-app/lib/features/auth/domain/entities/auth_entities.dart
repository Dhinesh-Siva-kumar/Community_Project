import 'package:freezed_annotation/freezed_annotation.dart';

import 'app_user.dart';

part 'auth_entities.freezed.dart';

@freezed
abstract class Country with _$Country {
  const factory Country({
    required int id,
    required String name,
    required String iso2,
    required String dialCode,
    required String flagEmoji,
  }) = _Country;
}

/// Result of asking the backend to send an OTP.
@freezed
abstract class OtpDispatch with _$OtpDispatch {
  const factory OtpDispatch({
    required String message,

    /// Only present when the backend runs in development mode or has no
    /// SMS/WhatsApp provider configured — lets you test without a real SMS.
    String? devOtp,
  }) = _OtpDispatch;
}

/// `GET /auth/lookup-user` — used by forgot-password to pre-fill the dial code.
@freezed
abstract class UserLookup with _$UserLookup {
  const factory UserLookup({
    required bool found,
    String? dialCode,
    String? countryName,
  }) = _UserLookup;
}

/// Everything the register form collects. `phoneNo` is the full E.164-ish
/// number (`dialCode + digits`), exactly what the web app sends.
@freezed
abstract class RegistrationData with _$RegistrationData {
  const factory RegistrationData({
    required String userName,
    required String displayName,
    required String phoneNo,
    required String password,
    required int countryId,
    String? email,
    String? heardAbout,
  }) = _RegistrationData;
}

/// Result of `POST /auth/google/initiate`.
sealed class GoogleAuthOutcome {
  const GoogleAuthOutcome();
}

/// Signed in (existing Google account, or a new one created silently).
final class GoogleSignedIn extends GoogleAuthOutcome {
  const GoogleSignedIn(this.user, {required this.isNewUser});
  final AppUser user;
  final bool isNewUser;
}

/// The name-derived username is taken — the user picks one, then
/// `completeGoogleSignUp` creates the account.
final class GoogleNeedsUsername extends GoogleAuthOutcome {
  const GoogleNeedsUsername(this.suggestedUsername);
  final String suggestedUsername;
}
