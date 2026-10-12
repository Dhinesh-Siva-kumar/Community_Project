import 'package:dio/dio.dart';
import 'package:tamilya/core/i18n/i18n.dart';

/// Every failure coming out of the network layer is turned into this.
///
/// The backend's central `errorHandler` produces three body shapes, all
/// handled here:
///  * `AppError`  → `{ statusCode, message, code?, requestId }`
///  * Zod errors  → `{ statusCode: 400, error, code: 'VALIDATION_ERROR', fields: { field: [msg] } }`
///  * rate limit  → `{ statusCode: 429, message }`
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.fieldErrors = const {},
    this.requestId,
  });

  factory ApiException.fromDioException(DioException e) {
    final inner = e.error;
    if (inner is ApiException) return inner;

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return ApiException(
          message: tr('The server took too long to respond. Please try again.'),
          code: timeoutCode,
        );
      case DioExceptionType.connectionError:
        return ApiException(
          message: tr("Can't reach the server. Check your internet connection."),
          code: networkCode,
        );
      case DioExceptionType.cancel:
        return ApiException(message: tr('Request cancelled.'), code: 'CANCELLED');
      case DioExceptionType.badCertificate:
        return ApiException(
          message: tr('Secure connection to the server failed.'),
          code: networkCode,
        );
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        final response = e.response;
        if (response == null) {
          return ApiException(
            message: tr("Can't reach the server. Check your internet connection."),
            code: networkCode,
          );
        }
        return ApiException.fromResponse(response.statusCode, response.data);
    }
  }

  factory ApiException.fromResponse(int? statusCode, Object? body) {
    if (body is! Map) {
      return ApiException(
        statusCode: statusCode,
        message: _fallbackMessage(statusCode),
      );
    }

    final fieldErrors = <String, String>{};
    final fields = body['fields'];
    if (fields is Map) {
      fields.forEach((key, value) {
        if (value is List && value.isNotEmpty) {
          fieldErrors['$key'] = '${value.first}';
        } else if (value is String && value.isNotEmpty) {
          fieldErrors['$key'] = value;
        }
      });
    }

    final code = body['code'] is String ? body['code'] as String : null;
    final rawMessage = body['message'];
    String message;
    if (rawMessage is String && rawMessage.isNotEmpty) {
      message = rawMessage;
    } else if (code == validationCode) {
      message = fieldErrors.isNotEmpty
          ? 'Please check the highlighted fields.'
          : 'Some of the details you entered are invalid.';
    } else {
      message = _fallbackMessage(statusCode);
    }

    return ApiException(
      statusCode: statusCode,
      message: message,
      code: code,
      fieldErrors: fieldErrors,
      requestId: body['requestId'] is String ? body['requestId'] as String : null,
    );
  }

  static const networkCode = 'NETWORK_ERROR';
  static const timeoutCode = 'TIMEOUT';
  static const validationCode = 'VALIDATION_ERROR';

  /// User-facing message (the backend's English message when it sent one).
  final String message;
  final int? statusCode;

  /// Backend error code such as `INVALID_CREDENTIALS` or `TOKEN_EXPIRED`.
  final String? code;

  /// Per-field errors keyed by the backend's field name (e.g. `user_name`).
  final Map<String, String> fieldErrors;
  final String? requestId;

  bool get isUnauthorized => statusCode == 401;
  bool get isNetworkError => code == networkCode || code == timeoutCode;

  static String _fallbackMessage(int? statusCode) => switch (statusCode) {
        400 => 'Some of the details you entered are invalid.',
        401 => 'Your session has expired. Please log in again.',
        403 => "You don't have permission to do that.",
        404 => "We couldn't find what you were looking for.",
        409 => 'That conflicts with an existing record.',
        429 => 'Too many requests. Please wait a moment and try again.',
        final int s when s >= 500 => 'Something went wrong on our side. Please try again.',
        _ => 'Something went wrong. Please try again.',
      };

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}
