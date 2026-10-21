import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/app_config.dart';

/// Wraps `google_sign_in` (v7) and hands out Google ID tokens.
///
/// Tokens are requested for the backend's *web* client ID (`serverClientId`
/// on Android/iOS, `clientId` on web), so `POST /auth/google/*` verifies them
/// without any backend change.
class GoogleAuthService {
  GoogleAuthService(this._config);

  final AppConfig _config;
  Future<void>? _init;

  bool get isEnabled => _config.googleSignInEnabled;

  Future<void> ensureInitialized() => _init ??= GoogleSignIn.instance.initialize(
        clientId: kIsWeb
            ? _config.googleWebClientId
            : (defaultTargetPlatform == TargetPlatform.iOS && _config.googleIosClientId.isNotEmpty
                ? _config.googleIosClientId
                : null),
        serverClientId: kIsWeb ? null : _config.googleWebClientId,
      );

  /// ID tokens from sign-ins completed outside [signIn] — on web, the
  /// Google-rendered button reports through this stream.
  Stream<String> get idTokens => GoogleSignIn.instance.authenticationEvents
      .map((e) => e is GoogleSignInAuthenticationEventSignIn ? e.user.authentication.idToken : null)
      .where((t) => t != null)
      .cast<String>();

  /// Whether [signIn] works here (false on web: use the rendered button).
  bool get supportsSignIn => GoogleSignIn.instance.supportsAuthenticate();

  /// Opens the account picker. Returns null if the user cancelled.
  Future<String?> signIn() async {
    await ensureInitialized();
    try {
      // Start fresh so the account picker always shows.
      await GoogleSignIn.instance.signOut();
      final account = await GoogleSignIn.instance.authenticate();
      return account.authentication.idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      rethrow;
    }
  }
}

final googleAuthServiceProvider = Provider<GoogleAuthService>(
  (ref) => GoogleAuthService(ref.watch(appConfigProvider)),
);
