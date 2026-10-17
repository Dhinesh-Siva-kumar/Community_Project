import '../entities/app_user.dart';
import '../entities/auth_entities.dart';

/// All methods throw `ApiException` on failure.
abstract interface class AuthRepository {
  /// Returns the stored session's user, or null if there is no usable session.
  Future<AppUser?> restoreSession();

  Future<AppUser> login({required String identifier, required String password});

  Future<AppUser> getCurrentUser();

  /// Clears the server-side refresh token (best effort) and local tokens.
  Future<void> logout();

  // ── Registration: sendRegistrationOtp → verifyRegistrationOtp → register ──

  Future<List<Country>> getCountries();

  Future<bool> isUsernameTaken(String username);

  Future<OtpDispatch> sendRegistrationOtp(String mobile);

  Future<void> verifyRegistrationOtp({required String mobile, required String otp});

  Future<AppUser> register(RegistrationData data);

  // ── Google: initiate → (needs username?) → complete ──

  /// [credential] is a Google ID token; [countryId] is stored on new accounts.
  Future<GoogleAuthOutcome> googleInitiate({required String credential, int? countryId});

  Future<AppUser> completeGoogleSignUp({
    required String credential,
    required String username,
    int? countryId,
  });

  // ── Forgot password: lookupUser → sendPasswordResetOtp → resetPassword ──

  Future<UserLookup> lookupUser(String usernameOrEmail);

  Future<OtpDispatch> sendPasswordResetOtp({
    required String usernameOrEmail,
    required String phoneNumber,
  });

  Future<void> resetPassword({
    required String usernameOrEmail,
    required String phoneNumber,
    required String otp,
    required String newPassword,
  });
}
