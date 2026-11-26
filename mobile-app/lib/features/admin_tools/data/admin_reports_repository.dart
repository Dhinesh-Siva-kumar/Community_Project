import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/utils/date_utils.dart';

/// A member's report of some content or account (`GET /reports`).
class AdminReport {
  const AdminReport({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.reason,
    required this.status,
    this.targetLabel,
    this.details,
    this.adminNote,
    this.resolvedByName,
    this.reporterId,
    this.reporterName,
    this.createdAt,
    this.resolvedAt,
  });

  factory AdminReport.fromJson(Map<String, dynamic> j) {
    String? s(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
    final reporter = j['reporter'] is Map ? (j['reporter'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return AdminReport(
      id: '${j['id']}',
      targetType: '${j['targetType']}',
      targetId: '${j['targetId']}',
      reason: '${j['reason']}',
      status: '${j['status']}',
      targetLabel: s(j['targetLabel']),
      details: s(j['details']),
      adminNote: s(j['adminNote']),
      resolvedByName: s(j['resolvedByName']),
      reporterId: s(reporter['id']),
      reporterName: s(reporter['displayName']) ?? s(reporter['userName']),
      createdAt: parseServerDate(j['createdAt'] as String?),
      resolvedAt: parseServerDate(j['resolvedAt'] as String?),
    );
  }

  final String id, targetType, targetId, reason, status;
  final String? targetLabel, details, adminNote, resolvedByName, reporterId, reporterName;
  final DateTime? createdAt, resolvedAt;

  bool get isPending => status == 'PENDING';
}

/// Filters for the Reports list.
class AdminReportQuery {
  const AdminReportQuery({this.status = 'PENDING', this.targetType, this.targetId, this.search = ''});

  final String? status, targetType, targetId;
  final String search;

  AdminReportQuery copyWith({
    String? status,
    bool clearStatus = false,
    String? targetType,
    bool clearType = false,
    String? targetId,
    String? search,
  }) =>
      AdminReportQuery(
        status: clearStatus ? null : (status ?? this.status),
        targetType: clearType ? null : (targetType ?? this.targetType),
        targetId: targetId ?? this.targetId,
        search: search ?? this.search,
      );
}

/// Content reports for admins (`/api/reports`). Throws `ApiException`.
class AdminReportsRepository {
  AdminReportsRepository(this._dio);

  final Dio _dio;

  Future<Paged<AdminReport>> list(AdminReportQuery q, {int page = 1}) => guardApi(() async {
        final res = await _dio.get<Object?>('/reports', queryParameters: {
          'page': page,
          'limit': 20,
          'status': ?q.status,
          'targetType': ?q.targetType,
          'targetId': ?q.targetId,
          if (q.search.trim().isNotEmpty) 'search': q.search.trim(),
        });
        final json = jsonObject(res.data);
        final paging = json['pagination'] is Map ? (json['pagination'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
        int? n(Object? v) => v is num ? v.toInt() : null;
        return Paged(
          items: parseList(json['data'], AdminReport.fromJson),
          page: n(paging['page']) ?? page,
          totalPages: n(paging['totalPages']) ?? 1,
          total: n(paging['total']),
        );
      });

  Future<int> pendingCount() => guardApi(() async => parseCount((await _dio.get<Object?>('/reports/pending-count')).data));

  /// [reviewed] true = acted on it, false = dismissed. [blockUser] also blocks
  /// a reported member (only for USER reports; the server refuses admins).
  Future<void> resolve(String id, {required bool reviewed, String? note, bool blockUser = false}) => guardApi(
        () => _dio.patch<Object?>('/reports/${Uri.encodeComponent(id)}', data: {
          'status': reviewed ? 'REVIEWED' : 'DISMISSED',
          if (note != null && note.trim().isNotEmpty) 'adminNote': note.trim(),
          'blockTarget': blockUser,
        }),
      );
}

final adminReportsRepositoryProvider =
    Provider<AdminReportsRepository>((ref) => AdminReportsRepository(ref.watch(dioProvider)));
