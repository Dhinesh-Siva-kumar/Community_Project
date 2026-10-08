import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppEnvironment { dev, prod }

/// Build-time configuration, supplied with
/// `flutter run --dart-define-from-file=env/<env>.json`.
///
/// Nothing environment-specific is hard-coded in the app: every value here
/// comes from the JSON file in `env/`.
class AppConfig {
  const AppConfig({required this.apiBaseUrl, required this.environment});

  factory AppConfig.fromEnvironment() {
    const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
    const env = String.fromEnvironment('ENV', defaultValue: 'dev');
    return AppConfig(
      apiBaseUrl: apiBaseUrl.endsWith('/')
          ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
          : apiBaseUrl,
      environment: env == 'prod' ? AppEnvironment.prod : AppEnvironment.dev,
    );
  }

  /// Base URL including the `/api` prefix, e.g. `http://10.0.2.2:3000/api`.
  final String apiBaseUrl;
  final AppEnvironment environment;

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
