import 'package:dio/dio.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/auth_interceptor.dart';
import '../../../../core/network/dio_client.dart';
import '../models/auth_dtos.dart';

/// Thin HTTP wrapper over the backend auth endpoints. Throws [ApiException].
class AuthRemoteDataSource {
  AuthRemoteDataSource(this._dio);

  final Dio _dio;

  /// Public endpoints: never send (or try to refresh) a bearer token.
  static final _public = Options(extra: {AuthInterceptor.skipAuth: true});

  Future<AuthResponseDto> login(LoginRequest request) => guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.login,
          data: request.toJson(),
          options: _public,
        );
        return AuthResponseDto.fromJson(_body(res));
      });

  Future<AuthResponseDto> register(RegisterRequest request) => guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.register,
          data: request.toJson(),
          options: _public,
        );
        return AuthResponseDto.fromJson(_body(res));
      });

  Future<UserDto> me() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(ApiEndpoints.me);
        return UserDto.fromJson(_body(res));
      });

  Future<void> logout() => guardApi(() async {
        await _dio.post<void>(ApiEndpoints.logout);
      });

  Future<List<CountryDto>> countries() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          ApiEndpoints.countries,
          options: _public,
        );
        final data = _body(res)['data'];
        if (data is! List) throw _malformed();
        return data
            .whereType<Map<String, dynamic>>()
            .map(CountryDto.fromJson)
            .toList();
      });

  Future<bool> usernameExists(String username) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          ApiEndpoints.checkUsername(username),
          options: _public,
        );
        return _body(res)['exists'] == true;
      });

  Future<OtpSentDto> sendOtp(String mobile) => guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.sendOtp,
          data: {'mobile': mobile},
          options: _public,
        );
        return OtpSentDto.fromJson(_body(res));
      });

  Future<void> verifyOtp({required String mobile, required String otp}) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.verifyOtp,
          data: {'mobile': mobile, 'otp': otp},
          options: _public,
        );
        // Backend answers 400 on failure; guard against `success: false` too.
        final body = _body(res);
        if (body['success'] != true) {
          throw ApiException(
            statusCode: 400,
            message: body['message'] is String ? body['message'] as String : 'Invalid OTP',
            code: 'OTP_VERIFICATION_FAILED',
          );
        }
      });

  /// Raw body: either `{ needsUsername: true, suggestedUsername }` or an
  /// auth response (`accessToken`, `refreshToken`, `user`, `isNewUser`).
  Future<Map<String, dynamic>> googleInitiate({required String credential, int? countryId}) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.googleInitiate,
          data: {'credential': credential, 'country_id': ?countryId},
          options: _public,
        );
        return _body(res);
      });

  Future<AuthResponseDto> googleComplete({
    required String credential,
    required String username,
    int? countryId,
  }) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.googleComplete,
          data: {'credential': credential, 'username': username, 'country_id': ?countryId},
          options: _public,
        );
        return AuthResponseDto.fromJson(_body(res));
      });

  Future<UserLookupDto> lookupUser(String query) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          ApiEndpoints.lookupUser,
          queryParameters: {'q': query},
          options: _public,
        );
        return UserLookupDto.fromJson(_body(res));
      });

  Future<OtpSentDto> forgotPasswordSendOtp({
    required String usernameOrEmail,
    required String phoneNumber,
  }) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.forgotPasswordSendOtp,
          data: {'usernameOrEmail': usernameOrEmail, 'phoneNumber': phoneNumber},
          options: _public,
        );
        return OtpSentDto.fromJson(_body(res));
      });

  Future<void> resetPassword(ResetPasswordRequest request) => guardApi(() async {
        await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.resetPasswordVerify,
          data: request.toJson(),
          options: _public,
        );
      });

  static Map<String, dynamic> _body(Response<Map<String, dynamic>> res) =>
      res.data ?? (throw _malformed());

  static ApiException _malformed() => ApiException(
        message: tr('Unexpected response from the server.'),
        code: 'MALFORMED_RESPONSE',
      );
}
