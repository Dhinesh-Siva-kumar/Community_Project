import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/core/network/api_exception.dart';
import 'package:tamilya/core/storage/token_storage.dart';
import 'package:tamilya/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:tamilya/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:tamilya/features/auth/domain/entities/auth_entities.dart';

import '../../../helpers/api_harness.dart';

const _user = {
  'id': '6a1f…-uuid',
  'email': 'jo@example.com',
  'userName': 'jo',
  'displayName': 'Jo Kumar',
  'phoneNo': '+919876543210',
  'avatar': null,
  'role': 'USER',
  'roleLevel': 1,
  'countryId': 99,
  'country': 'India',
  'profileCompletion': 40, // extra keys must be ignored
};

void main() {
  late ApiHarness api;
  late TokenStorage storage;
  late AuthRepositoryImpl repo;

  void on(String route, List<ApiRoute> responses) => api.on(route, responses);
  Map<String, dynamic> bodyOf(RequestOptions o) => ApiHarness.bodyOf(o);
  Future<void> signIn() => api.signIn();

  setUpAll(() {
    registerFallbackValue(RequestOptions());
  });

  setUp(() {
    api = ApiHarness();
    storage = api.storage;
    repo = AuthRepositoryImpl(remote: AuthRemoteDataSource(api.dio), storage: storage);
  });

  group('login', () {
    test('posts identifier/password, stores tokens and returns the user', () async {
      on('POST /auth/login', [
        (200, {'accessToken': 'a', 'refreshToken': 'r', 'user': _user}),
      ]);

      final user = await repo.login(identifier: '  jo  ', password: 'secret1');

      expect(user.displayName, 'Jo Kumar');
      expect(user.userName, 'jo');
      expect(user.countryId, 99);
      final req = api.requests.single;
      expect(req.uri.toString(), 'http://test.local/api/auth/login');
      expect(bodyOf(req), {'identifier': 'jo', 'password': 'secret1'});
      expect(req.headers.containsKey('Authorization'), isFalse);
      final tokens = await storage.read();
      expect(tokens?.accessToken, 'a');
      expect(tokens?.refreshToken, 'r');
    });

    test('surfaces backend error and stores nothing on bad credentials', () async {
      on('POST /auth/login', [
        (401, {'statusCode': 401, 'message': 'Invalid credentials', 'code': 'INVALID_CREDENTIALS'}),
      ]);

      await expectLater(
        repo.login(identifier: 'jo', password: 'wrong1'),
        throwsA(isA<ApiException>()
            .having((e) => e.code, 'code', 'INVALID_CREDENTIALS')
            .having((e) => e.message, 'message', 'Invalid credentials')),
      );
      expect(await storage.read(), isNull);
      // A 401 on a public endpoint must never trigger a token refresh.
      expect(api.requests, hasLength(1));
      expect(api.sessionExpiredCalls, 0);
    });

    test('maps transport failures to a network ApiException', () async {
      when(() => api.adapter.fetch(any(), any(), any())).thenThrow(
        DioException.connectionError(
          requestOptions: RequestOptions(path: '/auth/login'),
          reason: 'Connection refused',
        ),
      );

      await expectLater(
        repo.login(identifier: 'jo', password: 'secret1'),
        throwsA(isA<ApiException>().having((e) => e.isNetworkError, 'network', isTrue)),
      );
    });
  });

  group('register', () {
    const data = RegistrationData(
      userName: 'jo',
      displayName: 'Jo Kumar',
      phoneNo: '+919876543210',
      password: 'Abcdef1!',
      countryId: 99,
      email: '',
    );

    test('sends snake_case body (backend RegisterDto) and omits empty email', () async {
      on('POST /auth/register', [
        (201, {'accessToken': 'a', 'refreshToken': 'r', 'user': _user}),
      ]);

      await repo.register(data);

      expect(bodyOf(api.requests.single), {
        'user_name': 'jo',
        'display_name': 'Jo Kumar',
        'phone_no': '+919876543210',
        'password': 'Abcdef1!',
        'country_id': 99,
      });
      expect((await storage.read())?.accessToken, 'a');
    });

    test('exposes Zod field errors keyed by backend field name', () async {
      on('POST /auth/register', [
        (400, {
          'statusCode': 400,
          'error': 'Validation Error',
          'code': 'VALIDATION_ERROR',
          'fields': {'user_name': ['Username is required']},
        }),
      ]);

      await expectLater(
        repo.register(data),
        throwsA(isA<ApiException>().having(
          (e) => e.fieldErrors['user_name'],
          'user_name error',
          'Username is required',
        )),
      );
    });
  });

  group('OTP', () {
    test('sendRegistrationOtp returns devOtp when the server provides it', () async {
      on('POST /send-otp', [
        (200, {'success': true, 'message': 'OTP sent', 'devOtp': '123456'}),
      ]);

      final res = await repo.sendRegistrationOtp('+919876543210');

      expect(res.devOtp, '123456');
      expect(bodyOf(api.requests.single), {'mobile': '+919876543210'});
    });

    test('verifyRegistrationOtp throws on an invalid code', () async {
      on('POST /verify-otp', [
        (400, {'statusCode': 400, 'message': 'Invalid OTP', 'code': 'OTP_VERIFICATION_FAILED'}),
      ]);

      await expectLater(
        repo.verifyRegistrationOtp(mobile: '+919876543210', otp: '000000'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Invalid OTP')),
      );
    });
  });

  group('Google', () {
    test('initiate signs in and stores tokens when the backend creates/logs in', () async {
      on('POST /auth/google/initiate', [
        (200, {'needsUsername': false, 'isNewUser': true, 'accessToken': 'a', 'refreshToken': 'r', 'user': _user}),
      ]);

      final outcome = await repo.googleInitiate(credential: 'id-token', countryId: 99);

      expect(outcome, isA<GoogleSignedIn>().having((o) => o.isNewUser, 'isNewUser', isTrue));
      expect(bodyOf(api.requests.single), {'credential': 'id-token', 'country_id': 99});
      expect((await storage.read())?.accessToken, 'a');
    });

    test('initiate asks for a username without starting a session', () async {
      on('POST /auth/google/initiate', [
        (200, {'needsUsername': true, 'suggestedUsername': 'jo_1'}),
      ]);

      final outcome = await repo.googleInitiate(credential: 'id-token');

      expect(outcome, isA<GoogleNeedsUsername>().having((o) => o.suggestedUsername, 'suggested', 'jo_1'));
      expect(bodyOf(api.requests.single), {'credential': 'id-token'});
      expect(await storage.read(), isNull);
    });

    test('complete sends the chosen username and stores tokens', () async {
      on('POST /auth/google/complete', [
        (200, {'isNewUser': true, 'accessToken': 'a', 'refreshToken': 'r', 'user': _user}),
      ]);

      final user = await repo.completeGoogleSignUp(credential: 'id-token', username: ' jo_2 ', countryId: 99);

      expect(user.userName, 'jo');
      expect(bodyOf(api.requests.single), {'credential': 'id-token', 'username': 'jo_2', 'country_id': 99});
      expect((await storage.read())?.refreshToken, 'r');
    });
  });

  group('session', () {
    test('restoreSession returns null without calling the API when no token', () async {
      expect(await repo.restoreSession(), isNull);
      expect(api.requests, isEmpty);
    });

    test('getCurrentUser sends the bearer token', () async {
      await signIn();
      on('GET /auth/me', [(200, _user)]);

      final user = await repo.getCurrentUser();

      expect(user.id, _user['id']);
      expect(api.requests.single.headers['Authorization'], 'Bearer access-1');
    });

    test('expired access token is refreshed once and the request replayed', () async {
      await signIn();
      on('GET /auth/me', [
        (401, {'statusCode': 401, 'message': 'Token expired', 'code': 'TOKEN_EXPIRED'}),
        (200, _user),
      ]);
      on('POST /auth/refresh', [
        (200, {'accessToken': 'access-2', 'refreshToken': 'refresh-2'}),
      ]);

      final user = await repo.restoreSession();

      expect(user?.userName, 'jo');
      expect(api.requests.map((r) => '${r.method} ${r.path}'), [
        'GET /auth/me',
        'POST /auth/refresh',
        'GET /auth/me',
      ]);
      expect(bodyOf(api.requests[1]), {'refreshToken': 'refresh-1'});
      expect(api.requests[2].headers['Authorization'], 'Bearer access-2');
      final tokens = await storage.read();
      expect(tokens?.accessToken, 'access-2');
      expect(tokens?.refreshToken, 'refresh-2');
      expect(api.sessionExpiredCalls, 0);
    });

    test('concurrent 401s share a single refresh', () async {
      await signIn();
      on('GET /auth/me', [
        (401, {'statusCode': 401, 'code': 'TOKEN_EXPIRED'}),
        (401, {'statusCode': 401, 'code': 'TOKEN_EXPIRED'}),
        (200, _user),
      ]);
      on('POST /auth/refresh', [
        (200, {'accessToken': 'access-2', 'refreshToken': 'refresh-2'}),
      ]);

      await Future.wait([repo.getCurrentUser(), repo.getCurrentUser()]);

      expect(api.requests.where((r) => r.path == '/auth/refresh'), hasLength(1));
    });

    test('rejected refresh token ends the session', () async {
      await signIn();
      on('GET /auth/me', [
        (401, {'statusCode': 401, 'code': 'TOKEN_EXPIRED'}),
      ]);
      on('POST /auth/refresh', [
        (401, {'statusCode': 401, 'message': 'Invalid refresh token', 'code': 'INVALID_REFRESH_TOKEN'}),
      ]);

      expect(await repo.restoreSession(), isNull);
      expect(await storage.read(), isNull);
      expect(api.sessionExpiredCalls, 1);
    });

    test('offline during refresh keeps the session', () async {
      await signIn();
      on('GET /auth/me', [
        (401, {'statusCode': 401, 'code': 'TOKEN_EXPIRED'}),
      ]);
      on('POST /auth/refresh', [
        (503, {'statusCode': 503, 'message': 'Service unavailable'}),
      ]);

      await expectLater(repo.restoreSession(), throwsA(isA<ApiException>()));
      expect(await storage.read(), isNotNull);
      expect(api.sessionExpiredCalls, 0);
    });

    test('logout clears local tokens even if the server call fails', () async {
      await signIn();
      on('POST /auth/logout', [
        (500, {'statusCode': 500, 'message': 'Internal server error'}),
      ]);

      await repo.logout();

      expect(api.requests.single.headers['Authorization'], 'Bearer access-1');
      expect(await storage.read(), isNull);
    });
  });

  test('getCountries maps the master-data payload', () async {
    on('GET /master-data/countries', [
      (200, {
        'success': true,
        'count': 1,
        'data': [
          {'id': 99, 'name': 'India', 'iso2': 'IN', 'dial_code': '+91', 'flag_emoji': '🇮🇳'},
        ],
      }),
    ]);

    final countries = await repo.getCountries();

    expect(countries.single.dialCode, '+91');
    expect(countries.single.flagEmoji, '🇮🇳');
  });

  test('isUsernameTaken URL-encodes the username', () async {
    on('GET /auth/check-username/a%20b', [
      (200, {'exists': true}),
    ]);

    expect(await repo.isUsernameTaken('a b'), isTrue);
  });
}
