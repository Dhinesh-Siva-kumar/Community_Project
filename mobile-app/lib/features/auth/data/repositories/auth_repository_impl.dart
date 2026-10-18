import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/auth_entities.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';
import '../models/auth_dtos.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({required this._remote, required this._storage});

  final AuthRemoteDataSource _remote;
  final TokenStorage _storage;

  @override
  Future<AppUser?> restoreSession() async {
    if (await _storage.read() == null) return null;
    try {
      // An expired access token is refreshed transparently by AuthInterceptor.
      return await getCurrentUser();
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await _storage.clear();
        return null;
      }
      rethrow; // offline / server error — let the splash screen offer a retry
    }
  }

  @override
  Future<AppUser> login({required String identifier, required String password}) async {
    final res = await _remote.login(
      LoginRequest(identifier: identifier.trim(), password: password),
    );
    return _startSession(res);
  }

  @override
  Future<AppUser> getCurrentUser() async => (await _remote.me()).toEntity();

  @override
  Future<void> logout() async {
    try {
      await _remote.logout();
    } on ApiException {
      // Best effort — the local session ends regardless.
    } finally {
      await _storage.clear();
    }
  }

  @override
  Future<List<Country>> getCountries() async {
    final dtos = await _remote.countries();
    return dtos.map((d) => d.toEntity()).toList();
  }

  @override
  Future<bool> isUsernameTaken(String username) => _remote.usernameExists(username);

  @override
  Future<OtpDispatch> sendRegistrationOtp(String mobile) async {
    final res = await _remote.sendOtp(mobile);
    return OtpDispatch(message: res.message, devOtp: res.devOtp);
  }

  @override
  Future<void> verifyRegistrationOtp({required String mobile, required String otp}) =>
      _remote.verifyOtp(mobile: mobile, otp: otp);

  @override
  Future<AppUser> register(RegistrationData data) async {
    final res = await _remote.register(RegisterRequest.fromData(data));
    return _startSession(res);
  }

  @override
  Future<GoogleAuthOutcome> googleInitiate({required String credential, int? countryId}) async {
    final body = await _remote.googleInitiate(credential: credential, countryId: countryId);
    if (body['needsUsername'] == true) {
      return GoogleNeedsUsername(body['suggestedUsername'] as String? ?? '');
    }
    final user = await _startSession(AuthResponseDto.fromJson(body));
    return GoogleSignedIn(user, isNewUser: body['isNewUser'] == true);
  }

  @override
  Future<AppUser> completeGoogleSignUp({
    required String credential,
    required String username,
    int? countryId,
  }) async {
    final res = await _remote.googleComplete(
      credential: credential,
      username: username.trim(),
      countryId: countryId,
    );
    return _startSession(res);
  }

  @override
  Future<UserLookup> lookupUser(String usernameOrEmail) async {
    final res = await _remote.lookupUser(usernameOrEmail.trim());
    return UserLookup(
      found: res.found,
      dialCode: res.dialCode,
      countryName: res.countryName,
    );
  }

  @override
  Future<OtpDispatch> sendPasswordResetOtp({
    required String usernameOrEmail,
    required String phoneNumber,
  }) async {
    final res = await _remote.forgotPasswordSendOtp(
      usernameOrEmail: usernameOrEmail.trim(),
      phoneNumber: phoneNumber,
    );
    return OtpDispatch(message: res.message, devOtp: res.devOtp);
  }

  @override
  Future<void> resetPassword({
    required String usernameOrEmail,
    required String phoneNumber,
    required String otp,
    required String newPassword,
  }) =>
      _remote.resetPassword(
        ResetPasswordRequest(
          usernameOrEmail: usernameOrEmail.trim(),
          phoneNumber: phoneNumber,
          otp: otp,
          newPassword: newPassword,
        ),
      );

  Future<AppUser> _startSession(AuthResponseDto res) async {
    await _storage.save(
      AuthTokens(accessToken: res.accessToken, refreshToken: res.refreshToken),
    );
    return res.user.toEntity();
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    remote: AuthRemoteDataSource(ref.watch(dioProvider)),
    storage: ref.watch(tokenStorageProvider),
  );
});
