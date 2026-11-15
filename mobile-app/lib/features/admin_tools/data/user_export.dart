import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';

/// Columns of the users export — the same as the web's CSV export.
const userExportHeaders = [
  'ID', 'Display Name', 'Username', 'Email', 'Phone', 'Role', 'Status', 'Trusted',
  'Country', 'Location', 'Pincode', 'Professional Category', 'Interests', 'Bio',
  'Profile Completion %', 'Joined', 'Last Updated',
];

/// One `GET /users` row as export cells.
List<String> userExportRow(Map<String, dynamic> u) {
  String s(Object? v) => v == null ? '' : '$v';
  final interests = u['interests'] is List ? (u['interests'] as List).map((e) => '$e').join('; ') : '';
  return [
    s(u['id']), s(u['displayName']), s(u['userName']), s(u['email']), s(u['phoneNo']),
    s(u['role']),
    u['isBlocked'] == true ? 'Blocked' : (u['isActive'] == false ? 'Inactive' : 'Active'),
    u['isTrusted'] == true ? 'Yes' : 'No',
    s(u['country']), s(u['location']), s(u['pincode']), s(u['professionalCategory']), interests, s(u['bio']),
    s(u['profileCompletion']), s(u['createdAt']), s(u['updatedAt']),
  ];
}

/// RFC 4180 CSV: every cell quoted, quotes doubled, CRLF line ends. Starts
/// with a byte-order mark so Excel reads Tamil names as UTF-8.
String buildCsv(List<String> headers, List<List<String>> rows) {
  String cell(String v) => '"${v.replaceAll('"', '""')}"';
  final lines = [headers, ...rows].map((r) => r.map(cell).join(','));
  return '﻿${lines.join('\r\n')}\r\n';
}

/// Every user (all pages, ignoring the list's filters, like the web), as
/// UTF-8 CSV bytes. Throws `ApiException`.
Future<({List<int> bytes, int count})> exportUsersCsv(Dio dio) => guardApi(() async {
      const pageSize = 100;
      final rows = <List<String>>[];
      var page = 1;
      var totalPages = 1;
      do {
        final res = await dio.get<Object?>('/users', queryParameters: {'page': page, 'limit': pageSize});
        final json = jsonObject(res.data);
        for (final u in (json['data'] as List?) ?? const []) {
          if (u is Map) rows.add(userExportRow(u.cast<String, dynamic>()));
        }
        totalPages = (json['totalPages'] as num?)?.toInt() ?? 1;
        page++;
      } while (page <= totalPages && page <= 500);
      return (bytes: utf8.encode(buildCsv(userExportHeaders, rows)), count: rows.length);
    });
