import 'package:dio/dio.dart';

import '../storage/token_storage.dart';
import 'api_endpoints.dart';

/// Attaches `Authorization: Bearer <accessToken>` and recovers from 401s.
///
/// Mirrors the web app's `auth.interceptor.ts`:
///  * requests marked [skipAuth] (login, register, OTP, refresh…) go out bare;
///  * on a 401 it calls `POST /auth/refresh` once — concurrent 401s share the
///    same in-flight refresh — then replays the original request;
///  * if there is no refresh token or the refresh fails, tokens are cleared
///    and [onSessionExpired] fires so the app can return to the Greeting screen.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required Dio dio,
    required this._storage,
    required this._onSessionExpired,
    Dio? refreshDio,
  })  : _dio = dio,
        // A bare client (same base URL + transport, no interceptors) so the
        // refresh call can never recurse back into this interceptor.
        _refreshDio = refreshDio ??
            (Dio(dio.options.copyWith())..httpClientAdapter = dio.httpClientAdapter);

  /// Put `extra: {AuthInterceptor.skipAuth: true}` on public endpoints.
  static const skipAuth = 'skipAuth';
  static const _retried = 'authRetried';

  final Dio _dio;
  final Dio _refreshDio;
  final TokenStorage _storage;
  final void Function() _onSessionExpired;

  Future<String?>? _refreshing;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[skipAuth] != true) {
      final tokens = await _storage.read();
      if (tokens != null) {
        options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final shouldTryRefresh = err.response?.statusCode == 401 &&
        request.extra[skipAuth] != true &&
        request.extra[_retried] != true;
    if (!shouldTryRefresh) return handler.next(err);

    final sentToken = _bearerOf(request);
    final current = await _storage.read();
    if (current == null) {
      // Nothing to refresh with — this request was anonymous all along.
      return handler.next(err);
    }

    // Another request may already have refreshed while this one was in
    // flight; only refresh if we failed with the token we still hold.
    final String? newAccess;
    try {
      newAccess = current.accessToken != sentToken
          ? current.accessToken
          : await _refreshOnce(current.refreshToken);
    } on DioException catch (refreshError) {
      // Couldn't reach the server to refresh. Report *that* (offline,
      // timeout, 5xx…) instead of the 401, so callers don't mistake a flaky
      // connection for a logged-out session.
      return handler.next(err.copyWith(
        type: refreshError.type,
        response: refreshError.response,
        error: refreshError.error,
        message: refreshError.message,
      ));
    }

    if (newAccess == null) return handler.next(err);

    try {
      request.headers['Authorization'] = 'Bearer $newAccess';
      request.extra[_retried] = true;
      final response = await _dio.fetch<dynamic>(request);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  Future<String?> _refreshOnce(String refreshToken) {
    return _refreshing ??= _refresh(refreshToken).whenComplete(() {
      _refreshing = null;
    });
  }

  /// Returns the new access token, or null when the server rejected the
  /// refresh token (session over). Throws [DioException] on transient
  /// failures (offline, timeout, 429, 5xx) — the session is kept.
  Future<String?> _refresh(String refreshToken) async {
    try {
      final response = await _refreshDio.post<Map<String, dynamic>>(
        ApiEndpoints.refresh,
        data: {'refreshToken': refreshToken},
      );
      final body = response.data;
      final access = body?['accessToken'];
      final refresh = body?['refreshToken'];
      if (access is String && refresh is String) {
        await _storage.save(AuthTokens(accessToken: access, refreshToken: refresh));
        return access;
      }
    } on DioException catch (e) {
      // Offline / timeout / 429 / 5xx: the refresh token may still be valid,
      // so keep the session and just fail this request.
      final status = e.response?.statusCode;
      if (status != 400 && status != 401 && status != 403) rethrow;
    }
    // The server rejected the refresh token — the session is over.
    await _storage.clear();
    _onSessionExpired();
    return null;
  }

  static String? _bearerOf(RequestOptions options) {
    final header = options.headers['Authorization'];
    if (header is String && header.startsWith('Bearer ')) {
      return header.substring(7);
    }
    return null;
  }
}
