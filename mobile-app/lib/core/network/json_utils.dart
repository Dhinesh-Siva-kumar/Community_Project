import 'package:tamilya/core/i18n/i18n.dart';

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

/// One page of a paginated list.
class Paged<T> {
  const Paged({required this.items, this.page = 1, this.totalPages = 1, this.total});

  final List<T> items;
  final int page;
  final int totalPages;
  final int? total;

  bool get hasMore => page < totalPages;

  Paged<R> map<R>(R Function(T) f) =>
      Paged(items: items.map(f).toList(), page: page, totalPages: totalPages, total: total);
}

/// A `{ data, total, page, limit, totalPages }` body, keeping the paging info.
Paged<T> parsePaged<T>(Object? body, T Function(Map<String, dynamic>) fromJson) {
  final json = jsonObject(body);
  int? asInt(Object? v) => v is num ? v.toInt() : null;
  return Paged(
    items: parseList(json['data'], fromJson),
    page: asInt(json['page']) ?? 1,
    totalPages: asInt(json['totalPages']) ?? 1,
    total: asInt(json['total']),
  );
}

/// A `{ count: n }` body (unread / pending counters).
int parseCount(Object? body) {
  final count = jsonObject(body)['count'];
  return count is num ? count.toInt() : int.tryParse('$count') ?? 0;
}

ApiException _malformed() => ApiException(
      message: tr('Unexpected response from the server.'),
      code: 'MALFORMED_RESPONSE',
    );
