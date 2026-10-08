import 'api_exception.dart';

/// Response-body helpers for data sources. A body of the wrong shape throws
/// a `TypeError`, which `guardApi` reports as `MALFORMED_RESPONSE`.

/// The body as a JSON object.
Map<String, dynamic> jsonObject(Object? body) =>
    body is Map<String, dynamic> ? body : (throw _malformed());

/// A bare JSON array of objects, e.g. `GET /communities/suggested`.
List<T> parseList<T>(Object? body, T Function(Map<String, dynamic>) fromJson) {
  if (body is! List<dynamic>) throw _malformed();
  return body.map((e) => fromJson(e as Map<String, dynamic>)).toList();
}

/// A paginated `{ data: [...], total, page, limit, totalPages }` body.
List<T> parseDataList<T>(Object? body, T Function(Map<String, dynamic>) fromJson) =>
    parseList(jsonObject(body)['data'], fromJson);

/// A `{ count: n }` body (unread / pending counters).
int parseCount(Object? body) {
  final count = jsonObject(body)['count'];
  return count is num ? count.toInt() : int.tryParse('$count') ?? 0;
}

ApiException _malformed() => const ApiException(
      message: 'Unexpected response from the server.',
      code: 'MALFORMED_RESPONSE',
    );
