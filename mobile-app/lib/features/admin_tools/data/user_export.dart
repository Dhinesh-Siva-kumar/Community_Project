import 'package:dio/dio.dart';

import '../../../core/network/dio_client.dart';

/// Every user (ignoring the list's filters, like the web) as the server's
/// UTF-8 CSV. `GET /users/export` is Super Admin only and records the export
/// in the audit log (USER_DATA_EXPORTED). Throws `ApiException`.
Future<({List<int> bytes, int count})> exportUsersCsv(Dio dio) => guardApi(() async {
      final res = await dio.get<List<int>>('/users/export', options: Options(responseType: ResponseType.bytes));
      final bytes = res.data ?? const <int>[];
      return (bytes: bytes, count: countCsvRows(bytes));
    });

/// Data rows in a CSV export (lines outside quotes, minus the header).
int countCsvRows(List<int> bytes) {
  var lines = 0;
  var quoted = false;
  for (final b in bytes) {
    if (b == 0x22) quoted = !quoted;
    if (b == 0x0A && !quoted) lines++;
  }
  return lines > 0 ? lines - 1 : 0;
}
