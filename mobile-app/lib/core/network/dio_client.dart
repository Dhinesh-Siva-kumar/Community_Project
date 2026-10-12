import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../config/app_config.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';
import 'auth_interceptor.dart';

/// Builds the single [Dio] instance used for every API call.
Dio createDio({
  required AppConfig config,
  required TokenStorage storage,
  required void Function() onSessionExpired,
  HttpClientAdapter? adapter,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 30),
      headers: {
        'Accept': 'application/json',
        // The backend composes OTP texts in this language (see
        // backend services/request-context.ts). Phase 1 is English only.
        'Accept-Language': 'en',
      },
    ),
  );
  if (adapter != null) dio.httpClientAdapter = adapter;

  // Server messages (validation errors, OTP texts) in the app's language.
  dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
    options.headers['Accept-Language'] = currentLanguage.code;
    handler.next(options);
  }));
  if (config.isDev) dio.interceptors.add(_DevLogInterceptor());
  dio.interceptors.addAll([
    AuthInterceptor(
      dio: dio,
      storage: storage,
      onSessionExpired: onSessionExpired,
    ),
    _ApiExceptionInterceptor(config),
  ]);
  return dio;
}

/// Runs [request] and rethrows any [DioException] as an [ApiException], so
/// callers outside the network layer only ever deal with [ApiException].
Future<T> guardApi<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on DioException catch (e) {
    throw ApiException.fromDioException(e);
  } on TypeError {
    // A response body that doesn't match the expected DTO shape.
    throw ApiException(
      message: tr('Unexpected response from the server.'),
      code: 'MALFORMED_RESPONSE',
    );
  }
}

final dioProvider = Provider<Dio>((ref) {
  return createDio(
    config: ref.watch(appConfigProvider),
    storage: ref.watch(tokenStorageProvider),
    // Read lazily (at call time) — the auth controller itself depends on Dio.
    onSessionExpired: () =>
        ref.read(authControllerProvider.notifier).onSessionExpired(),
  );
});

/// Converts errors into [ApiException] (carried on `DioException.error`).
class _ApiExceptionInterceptor extends Interceptor {
  _ApiExceptionInterceptor(this._config);

  final AppConfig _config;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // Already converted (e.g. a replayed request that failed again).
    if (err.error is ApiException) return handler.next(err);

    var apiError = ApiException.fromDioException(err);
    if (_config.isDev && apiError.isNetworkError) {
      // The #1 local-dev problem is a wrong host (localhost vs 10.0.2.2 vs
      // LAN IP) — say exactly which URL was tried.
      apiError = ApiException(
        message: tr('${apiError.message}\n(dev) Tried ${_config.apiBaseUrl}'),
        code: apiError.code,
      );
    }
    handler.next(err.copyWith(error: apiError));
  }
}

/// Dev-only, one line per request. Never logs headers or bodies, so tokens
/// and passwords stay out of the console.
class _DevLogInterceptor extends Interceptor {
  static const _startKey = 'logStart';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startKey] = DateTime.now();
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    _log(response.requestOptions, response.statusCode);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _log(err.requestOptions, err.response?.statusCode, err.type.name);
    handler.next(err);
  }

  void _log(RequestOptions o, int? status, [String? error]) {
    final start = o.extra[_startKey];
    final ms = start is DateTime ? DateTime.now().difference(start).inMilliseconds : null;
    debugPrint('[API] ${o.method} ${o.path} → ${status ?? error} ${ms != null ? '(${ms}ms)' : ''}');
  }
}
