import 'package:freezed_annotation/freezed_annotation.dart';

part 'app_user.freezed.dart';

/// The signed-in user, as the app uses it. Built from `UserDto`.
@freezed
abstract class AppUser with _$AppUser {
  const factory AppUser({
    required String id,
    required String userName,
    required String displayName,
    required String role,
    String? email,
    String? phoneNo,
    String? avatar,
    int? countryId,
    String? country,
  }) = _AppUser;

  const AppUser._();

  bool get isAdmin => role == 'ADMIN';
}
