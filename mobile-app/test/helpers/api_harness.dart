import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/core/config/app_config.dart';
import 'package:tamilya/core/network/dio_client.dart';
import 'package:tamilya/core/storage/token_storage.dart';

/// Mocks Dio's transport, so requests run through the real Dio pipeline
/// (base URL, auth/refresh interceptor, error mapping) without a network.
class MockHttpAdapter extends Mock implements HttpClientAdapter {}

typedef ApiRoute = (int status, Object? body);

/// A real [Dio] (from `createDio`) over a scripted fake backend.
///
/// Call `registerFallbackValue(RequestOptions())` in `setUpAll` and
/// `FlutterSecureStorage.setMockInitialValues({})` happens in the constructor.
class ApiHarness {
  ApiHarness() {
    FlutterSecureStorage.setMockInitialValues({});
    storage = TokenStorage();
    when(() => adapter.fetch(any(), any(), any())).thenAnswer((inv) async {
      final options = inv.positionalArguments[0] as RequestOptions;
      requests.add(options);
      final key = '${options.method} ${options.path}';
      final queue = routes[key];
      if (queue == null) throw StateError('Unexpected request $key');
      final (status, body) = queue.length > 1 ? queue.removeAt(0) : queue.first;
      // A String body is sent as-is (e.g. a CSV export); anything else as JSON.
      return ResponseBody.fromString(
        body is String ? body : jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [body is String ? 'text/csv; charset=utf-8' : Headers.jsonContentType],
        },
      );
    });
    dio = createDio(
      config: const AppConfig(
        apiBaseUrl: 'http://test.local/api',
        environment: AppEnvironment.prod,
      ),
      storage: storage,
      onSessionExpired: () => sessionExpiredCalls++,
      adapter: adapter,
    );
  }

  final adapter = MockHttpAdapter();
  late final TokenStorage storage;
  late final Dio dio;
  int sessionExpiredCalls = 0;

  /// Every request the adapter received, in order.
  final requests = <RequestOptions>[];

  /// `'METHOD /path'` → queue of responses (last one repeats).
  final routes = <String, List<ApiRoute>>{};

  void on(String route, List<ApiRoute> responses) => routes[route] = [...responses];

  /// The single request made to [route] (`'METHOD /path'`).
  RequestOptions request(String route) =>
      requests.singleWhere((r) => '${r.method} ${r.path}' == route);

  static Map<String, dynamic> bodyOf(RequestOptions o) =>
      o.data is Map ? Map<String, dynamic>.from(o.data as Map) : <String, dynamic>{};

  Future<void> signIn({String access = 'access-1', String refresh = 'refresh-1'}) =>
      storage.save(AuthTokens(accessToken: access, refreshToken: refresh));
}
