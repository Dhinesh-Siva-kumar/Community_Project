import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/core/network/api_exception.dart';

void main() {
  test('parses backend AppError shape', () {
    final e = ApiException.fromResponse(401, {
      'statusCode': 401,
      'message': 'Invalid credentials',
      'code': 'INVALID_CREDENTIALS',
      'requestId': 'req-1',
    });
    expect(e.statusCode, 401);
    expect(e.message, 'Invalid credentials');
    expect(e.code, 'INVALID_CREDENTIALS');
    expect(e.requestId, 'req-1');
    expect(e.isUnauthorized, isTrue);
  });

  test('parses Zod validation shape into field errors', () {
    final e = ApiException.fromResponse(400, {
      'statusCode': 400,
      'error': 'Validation Error',
      'code': 'VALIDATION_ERROR',
      'fields': {
        'user_name': ['Username is required'],
        'password': ['Password must be at least 8 characters', 'other'],
      },
    });
    expect(e.code, ApiException.validationCode);
    expect(e.fieldErrors, {
      'user_name': 'Username is required',
      'password': 'Password must be at least 8 characters',
    });
    expect(e.message, 'Please check the highlighted fields.');
  });

  test('parses rate-limit shape (no code)', () {
    final e = ApiException.fromResponse(429, {
      'statusCode': 429,
      'message': 'Too many requests, please try again later.',
    });
    expect(e.message, 'Too many requests, please try again later.');
    expect(e.code, isNull);
  });

  test('falls back to a status message for non-JSON bodies', () {
    final e = ApiException.fromResponse(502, '<html>Bad gateway</html>');
    expect(e.message, contains('Something went wrong'));
  });

  test('maps connection problems to a network error', () {
    final e = ApiException.fromDioException(
      DioException.connectionError(
        requestOptions: RequestOptions(path: '/x'),
        reason: 'refused',
      ),
    );
    expect(e.isNetworkError, isTrue);
  });
}
