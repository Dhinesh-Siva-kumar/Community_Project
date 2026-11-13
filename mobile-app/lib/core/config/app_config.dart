import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppEnvironment { dev, prod }

/// Build-time configuration, supplied with
/// `flutter run --dart-define-from-file=env/<env>.json`.
///
/// Nothing environment-specific is hard-coded in the app: every value here
/// comes from the JSON file in `env/`.
class AppConfig {
  const AppConfig({
    required this.apiBaseUrl,
    required this.environment,
    this.googleWebClientId = '',
    this.googleIosClientId = '',
    this.pushEnabled = false,
  });

  factory AppConfig.fromEnvironment() {
    const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
    const env = String.fromEnvironment('ENV', defaultValue: 'dev');
    return AppConfig(
      googleWebClientId: const String.fromEnvironment('GOOGLE_WEB_CLIENT_ID'),
      googleIosClientId: const String.fromEnvironment('GOOGLE_IOS_CLIENT_ID'),
      pushEnabled: const bool.fromEnvironment('PUSH_ENABLED'),
      apiBaseUrl: apiBaseUrl.endsWith('/')
          ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
          : apiBaseUrl,
      environment: env == 'prod' ? AppEnvironment.prod : AppEnvironment.dev,
    );
  }

  /// Base URL including the `/api` prefix, e.g. `http://10.0.2.2:3000/api`.
  final String apiBaseUrl;
  final AppEnvironment environment;

  /// Origin the Socket.IO server listens on: [apiBaseUrl] without its `/api` prefix.
  String get socketBaseUrl =>
      apiBaseUrl.endsWith('/api') ? apiBaseUrl.substring(0, apiBaseUrl.length - 4) : apiBaseUrl;

  /// The backend's `GOOGLE_CLIENT_ID` (the *web* OAuth client). Mobile asks
  /// Google for ID tokens issued to this client, so the backend's existing
  /// audience check accepts them. Empty → Google sign-in is hidden.
  final String googleWebClientId;

  /// iOS OAuth client ID (iOS builds only; also needs the reversed ID as a
  /// URL scheme in `ios/Runner/Info.plist`).
  final String googleIosClientId;

  /// Turn on (`PUSH_ENABLED=true`) only in builds that ship the Firebase config
  /// (`google-services.json` + the google-services Gradle plugin on Android,
  /// `GoogleService-Info.plist` on iOS). Without it Firebase cannot start, and
  /// on iOS starting it without the plist aborts the app.
  final bool pushEnabled;

  /// Off on iOS: App Store guideline 4.8 requires Sign in with Apple whenever
  /// a third-party login is offered, so iOS uses email / phone login only.
  bool get googleSignInEnabled =>
      googleWebClientId.isNotEmpty && defaultTargetPlatform != TargetPlatform.iOS;

  bool get isDev => environment == AppEnvironment.dev;

  /// Null when the configuration is usable, otherwise a human-readable reason.
  String? get problem {
    if (apiBaseUrl.isEmpty) {
      return 'API_BASE_URL is not set.\n\nRun the app with:\n'
          'flutter run --dart-define-from-file=env/dev.json';
    }
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'API_BASE_URL "$apiBaseUrl" is not a valid URL.';
    }
    return null;
  }
}

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);
