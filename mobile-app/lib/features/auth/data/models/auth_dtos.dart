import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/app_user.dart';
import '../../domain/entities/auth_entities.dart';

part 'auth_dtos.freezed.dart';
part 'auth_dtos.g.dart';

// ── Responses ───────────────────────────────────────────────────────────────

/// `toClientUser()` in backend auth.service.ts (camelCase keys). Unknown
/// keys (profileCompletion, bio, …) are ignored until a later phase needs them.
@freezed
abstract class UserDto with _$UserDto {
  const factory UserDto({
    required String id,
    required String userName,
    required String displayName,
    @Default('USER') String role,
    String? email,
    String? phoneNo,
    String? avatar,
    int? countryId,
    String? country,
  }) = _UserDto;

  factory UserDto.fromJson(Map<String, dynamic> json) => _$UserDtoFromJson(json);

  const UserDto._();

  AppUser toEntity() => AppUser(
        id: id,
        userName: userName,
        displayName: displayName,
        role: role,
        email: email,
        phoneNo: phoneNo,
        avatar: avatar,
        countryId: countryId,
        country: country,
      );
}

/// Login / register response: `{ accessToken, refreshToken, user }`.
@freezed
abstract class AuthResponseDto with _$AuthResponseDto {
  const factory AuthResponseDto({
    required String accessToken,
    required String refreshToken,
    required UserDto user,
  }) = _AuthResponseDto;

  factory AuthResponseDto.fromJson(Map<String, dynamic> json) =>
      _$AuthResponseDtoFromJson(json);
}

/// `GET /master-data/countries` → `{ data: [CountryDto] }`.
@freezed
abstract class CountryDto with _$CountryDto {
  const factory CountryDto({
    required int id,
    required String name,
    @Default('') String iso2,
    @JsonKey(name: 'dial_code') @Default('') String dialCode,
    @JsonKey(name: 'flag_emoji') String? flagEmoji,
  }) = _CountryDto;

  factory CountryDto.fromJson(Map<String, dynamic> json) => _$CountryDtoFromJson(json);

  const CountryDto._();

  Country toEntity() => Country(
        id: id,
        name: name,
        iso2: iso2,
        dialCode: dialCode,
        flagEmoji: flagEmoji ?? '',
      );
}

/// `POST /send-otp` and `/auth/forgot-password/send-otp`.
@freezed
abstract class OtpSentDto with _$OtpSentDto {
  const factory OtpSentDto({
    @Default('OTP sent') String message,
    String? devOtp,
  }) = _OtpSentDto;

  factory OtpSentDto.fromJson(Map<String, dynamic> json) => _$OtpSentDtoFromJson(json);
}

@freezed
abstract class UserLookupDto with _$UserLookupDto {
  const factory UserLookupDto({
    required bool found,
    String? dialCode,
    String? countryName,
  }) = _UserLookupDto;

  factory UserLookupDto.fromJson(Map<String, dynamic> json) =>
      _$UserLookupDtoFromJson(json);
}

// ── Requests (field names match backend auth.dto.ts / otp.dto.ts) ──────────

@freezed
abstract class LoginRequest with _$LoginRequest {
  const factory LoginRequest({
    required String identifier,
    required String password,
  }) = _LoginRequest;

  factory LoginRequest.fromJson(Map<String, dynamic> json) =>
      _$LoginRequestFromJson(json);
}

@freezed
abstract class RegisterRequest with _$RegisterRequest {
  const factory RegisterRequest({
    @JsonKey(name: 'user_name') required String userName,
    @JsonKey(name: 'display_name') required String displayName,
    @JsonKey(name: 'phone_no') required String phoneNo,
    required String password,
    @JsonKey(name: 'country_id') required int countryId,
    String? email,
    @JsonKey(name: 'heard_about') String? heardAbout,
  }) = _RegisterRequest;

  factory RegisterRequest.fromJson(Map<String, dynamic> json) =>
      _$RegisterRequestFromJson(json);

  factory RegisterRequest.fromData(RegistrationData d) => RegisterRequest(
        userName: d.userName,
        displayName: d.displayName,
        phoneNo: d.phoneNo,
        password: d.password,
        countryId: d.countryId,
        email: (d.email?.isEmpty ?? true) ? null : d.email,
        heardAbout: (d.heardAbout?.isEmpty ?? true) ? null : d.heardAbout,
      );
}

@freezed
abstract class ResetPasswordRequest with _$ResetPasswordRequest {
  const factory ResetPasswordRequest({
    required String usernameOrEmail,
    required String phoneNumber,
    required String otp,
    required String newPassword,
  }) = _ResetPasswordRequest;

  factory ResetPasswordRequest.fromJson(Map<String, dynamic> json) =>
      _$ResetPasswordRequestFromJson(json);
}
