// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_dtos.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_UserDto _$UserDtoFromJson(Map<String, dynamic> json) => _UserDto(
  id: json['id'] as String,
  userName: json['userName'] as String,
  displayName: json['displayName'] as String,
  role: json['role'] as String? ?? 'USER',
  email: json['email'] as String?,
  phoneNo: json['phoneNo'] as String?,
  avatar: json['avatar'] as String?,
  countryId: (json['countryId'] as num?)?.toInt(),
  country: json['country'] as String?,
);

Map<String, dynamic> _$UserDtoToJson(_UserDto instance) => <String, dynamic>{
  'id': instance.id,
  'userName': instance.userName,
  'displayName': instance.displayName,
  'role': instance.role,
  'email': ?instance.email,
  'phoneNo': ?instance.phoneNo,
  'avatar': ?instance.avatar,
  'countryId': ?instance.countryId,
  'country': ?instance.country,
};

_AuthResponseDto _$AuthResponseDtoFromJson(Map<String, dynamic> json) =>
    _AuthResponseDto(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
      user: UserDto.fromJson(json['user'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$AuthResponseDtoToJson(_AuthResponseDto instance) =>
    <String, dynamic>{
      'accessToken': instance.accessToken,
      'refreshToken': instance.refreshToken,
      'user': instance.user,
    };

_CountryDto _$CountryDtoFromJson(Map<String, dynamic> json) => _CountryDto(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  iso2: json['iso2'] as String? ?? '',
  dialCode: json['dial_code'] as String? ?? '',
  flagEmoji: json['flag_emoji'] as String?,
);

Map<String, dynamic> _$CountryDtoToJson(_CountryDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'iso2': instance.iso2,
      'dial_code': instance.dialCode,
      'flag_emoji': ?instance.flagEmoji,
    };

_OtpSentDto _$OtpSentDtoFromJson(Map<String, dynamic> json) => _OtpSentDto(
  message: json['message'] as String? ?? 'OTP sent',
  devOtp: json['devOtp'] as String?,
);

Map<String, dynamic> _$OtpSentDtoToJson(_OtpSentDto instance) =>
    <String, dynamic>{'message': instance.message, 'devOtp': ?instance.devOtp};

_UserLookupDto _$UserLookupDtoFromJson(Map<String, dynamic> json) =>
    _UserLookupDto(
      found: json['found'] as bool,
      dialCode: json['dialCode'] as String?,
      countryName: json['countryName'] as String?,
    );

Map<String, dynamic> _$UserLookupDtoToJson(_UserLookupDto instance) =>
    <String, dynamic>{
      'found': instance.found,
      'dialCode': ?instance.dialCode,
      'countryName': ?instance.countryName,
    };

_LoginRequest _$LoginRequestFromJson(Map<String, dynamic> json) =>
    _LoginRequest(
      identifier: json['identifier'] as String,
      password: json['password'] as String,
    );

Map<String, dynamic> _$LoginRequestToJson(_LoginRequest instance) =>
    <String, dynamic>{
      'identifier': instance.identifier,
      'password': instance.password,
    };

_RegisterRequest _$RegisterRequestFromJson(Map<String, dynamic> json) =>
    _RegisterRequest(
      userName: json['user_name'] as String,
      displayName: json['display_name'] as String,
      phoneNo: json['phone_no'] as String,
      password: json['password'] as String,
      countryId: (json['country_id'] as num).toInt(),
      email: json['email'] as String?,
      heardAbout: json['heard_about'] as String?,
    );

Map<String, dynamic> _$RegisterRequestToJson(_RegisterRequest instance) =>
    <String, dynamic>{
      'user_name': instance.userName,
      'display_name': instance.displayName,
      'phone_no': instance.phoneNo,
      'password': instance.password,
      'country_id': instance.countryId,
      'email': ?instance.email,
      'heard_about': ?instance.heardAbout,
    };

_ResetPasswordRequest _$ResetPasswordRequestFromJson(
  Map<String, dynamic> json,
) => _ResetPasswordRequest(
  usernameOrEmail: json['usernameOrEmail'] as String,
  phoneNumber: json['phoneNumber'] as String,
  otp: json['otp'] as String,
  newPassword: json['newPassword'] as String,
);

Map<String, dynamic> _$ResetPasswordRequestToJson(
  _ResetPasswordRequest instance,
) => <String, dynamic>{
  'usernameOrEmail': instance.usernameOrEmail,
  'phoneNumber': instance.phoneNumber,
  'otp': instance.otp,
  'newPassword': instance.newPassword,
};
