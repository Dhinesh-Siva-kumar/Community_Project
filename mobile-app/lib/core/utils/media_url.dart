import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';

/// Turns an uploaded-file path from the API (`/uploads/...`) into a full URL.
/// Same rule as the web `ImageUrlPipe`: absolute, protocol-relative and
/// `data:` URLs pass through; relative paths are served by the API origin
/// (`API_BASE_URL` without its `/api` suffix).
String? resolveMediaUrl(String apiBaseUrl, String? path) {
  if (path == null) return null;
  final p = path.trim();
  if (p.isEmpty) return null;
  if (p.startsWith('http://') ||
      p.startsWith('https://') ||
      p.startsWith('data:') ||
      p.startsWith('//')) {
    return p;
  }
  final origin = apiBaseUrl.endsWith('/api')
      ? apiBaseUrl.substring(0, apiBaseUrl.length - 4)
      : apiBaseUrl;
  return p.startsWith('/') ? '$origin$p' : '$origin/$p';
}

typedef MediaResolver = String? Function(String? path);

final mediaResolverProvider = Provider<MediaResolver>((ref) {
  final base = ref.watch(appConfigProvider).apiBaseUrl;
  return (path) => resolveMediaUrl(base, path);
});
