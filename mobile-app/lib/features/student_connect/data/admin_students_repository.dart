import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/utils/date_utils.dart';
import 'student_connect_repository.dart';

/// A student row in the admin Students directory.
class AdminStudent {
  const AdminStudent({
    required this.userId,
    required this.name,
    required this.status,
    this.email,
    this.avatar,
    this.university,
    this.course,
    this.country,
    this.mentorStatus,
    this.isActive = true,
    this.createdAt,
  });

  final String userId, name;

  /// `verified`, `pending`, `needs_info` or `prospective`.
  final String status;
  final String? email, avatar, university, course, country, mentorStatus;
  final bool isActive;
  final DateTime? createdAt;
}

/// `GET /student-connect/admin/profiles/:userId`.
class AdminStudentDetail {
  const AdminStudentDetail({
    required this.summary,
    required this.profile,
    this.userName,
    this.previousCountry,
    this.region,
    this.connections = 0,
    this.reportsReceived = 0,
    this.reportsFiled = 0,
    this.documentName,
    this.documentMime,
  });

  final AdminStudent summary;
  final StudentProfile profile;
  final String? userName, previousCountry, region, documentName, documentMime;
  final int connections, reportsReceived, reportsFiled;

  bool get documentIsImage => documentMime?.startsWith('image/') ?? false;
}

class StudentReport {
  const StudentReport({
    required this.id,
    required this.reason,
    required this.status,
    this.reporter,
    this.reporterId,
    this.target,
    this.targetUserId,
    this.messagePreview,
    this.messageThreadId,
    this.adminNote,
    this.createdAt,
  });

  final String id, reason;

  /// `open`, `reviewed` or `dismissed`.
  final String status;
  final String? reporter, reporterId, target, targetUserId, messagePreview, messageThreadId, adminNote;
  final DateTime? createdAt;
}

/// One message in a reported conversation (admin moderation view).
typedef ModerationMessage = ({String id, String senderUserId, String text, DateTime? createdAt});

typedef NameCount = ({String name, int count});

typedef StudentStats = ({
  int total,
  int verified,
  int pending,
  int needsInfo,
  int mentors,
  int pendingMentors,
  int openReports,
  int inactive,
  int connections,
  int pendingRequests,
  int? chatThreads,
  List<NameCount> topCountries,
  List<NameCount> studyLevels,
});

/// Admin Student Connect tools. Every method throws `ApiException`.
class AdminStudentsRepository {
  AdminStudentsRepository(this._dio);

  final Dio _dio;

  static const _base = '/student-connect/admin';

  Future<StudentStats> stats() => guardApi(() async {
        final j = jsonObject((await _dio.get<Object?>('$_base/stats')).data);
        int n(String k) => (j[k] as num?)?.toInt() ?? 0;
        List<NameCount> counts(String k) => [
              if (j[k] is List<dynamic>)
                for (final e in j[k] as List<dynamic>)
                  if (e is Map<String, dynamic>) (name: '${e['name'] ?? '—'}', count: (e['count'] as num?)?.toInt() ?? 0),
            ];
        return (
          total: n('total'),
          verified: n('verified'),
          pending: n('pending'),
          needsInfo: n('needsInfo'),
          mentors: n('mentors'),
          pendingMentors: n('pendingMentors'),
          openReports: n('openReports'),
          inactive: n('inactive'),
          connections: n('connections'),
          pendingRequests: n('pendingRequests'),
          chatThreads: (j['chatThreads'] as num?)?.toInt(),
          topCountries: counts('topCountries'),
          studyLevels: counts('studyLevels'),
        );
      });

  /// [filters]: `countryId`, `studyLevel`, `mentorStatus`, `active`, `sortBy`, `sortDir`.
  Future<Paged<AdminStudent>> profiles({int page = 1, String? search, String? status, Map<String, String> filters = const {}}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>('$_base/profiles', queryParameters: {
          'page': page,
          'limit': 20,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          'status': ?status,
          ...filters,
        });
        return parsePaged(res.data, _student);
      });

  static String? _str(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

  static AdminStudent _student(Map<String, dynamic> j) {
    const s = _str;
    return AdminStudent(
      userId: '${j['userId']}',
      name: s(j['displayName']) ?? s(j['firstName']) ?? 'Student',
      status: s(j['status']) ?? 'pending',
      email: s(j['email']),
      avatar: s(j['avatar']) ?? s(j['photoUrl']),
      university: s(j['universityName']) ?? s(j['universityFreeText']),
      course: s(j['course']),
      country: s(j['countryName']),
      mentorStatus: s(j['mentorStatus']),
      isActive: j['isActive'] != false,
      createdAt: parseServerDate(s(j['createdAt'])),
    );
  }

  Future<AdminStudentDetail> student(String userId) => guardApi(() async {
        final j = jsonObject((await _dio.get<Object?>('$_base/profiles/${_u(userId)}')).data);
        int n(String k) => (j[k] as num?)?.toInt() ?? 0;
        final doc = j['verificationDocument'];
        return AdminStudentDetail(
          summary: _student(j),
          profile: parseStudent(j),
          userName: _str(j['userName']),
          previousCountry: _str(j['previousCountryName']),
          region: _str(j['regionName']),
          connections: n('connectionsCount'),
          reportsReceived: n('reportsReceivedCount'),
          reportsFiled: n('reportsFiledCount'),
          documentName: doc is Map<String, dynamic> ? _str(doc['name']) : null,
          documentMime: doc is Map<String, dynamic> ? _str(doc['mimeType']) : null,
        );
      });

  Future<List<ModerationMessage>> threadMessages(String threadId) => guardApi(() async {
        final res = await _dio.get<Object?>('/student-connect/chat-threads/${Uri.encodeComponent(threadId)}/messages/moderation');
        final data = res.data is List<dynamic> ? res.data as List<dynamic> : jsonObject(res.data)['data'] as List<dynamic>? ?? const [];
        return [
          for (final m in data)
            if (m is Map<String, dynamic>)
              (
                id: '${m['id']}',
                senderUserId: '${m['senderUserId']}',
                text: _str(m['text']) ?? '',
                createdAt: parseServerDate(_str('${m['createdAt'] ?? ''}')),
              ),
        ];
      });

  String _u(String userId) => Uri.encodeComponent(userId);

  Future<void> setActive(String userId, bool active) => guardApi(() async {
        await _dio.patch<Object?>('$_base/profiles/${_u(userId)}/status', data: {'isActive': active});
      });

  Future<void> revokeVerification(String userId, String reason) => guardApi(() async {
        await _dio.post<Object?>('$_base/profiles/${_u(userId)}/revoke-verification', data: {'reason': reason});
      });

  Future<void> revokeMentor(String userId, String reason) => guardApi(() async {
        await _dio.post<Object?>('$_base/profiles/${_u(userId)}/revoke-mentor', data: {'reason': reason});
      });

  Future<Paged<StudentReport>> reports({int page = 1, String? status}) => guardApi(() async {
        final res = await _dio.get<Object?>('$_base/reports', queryParameters: {
          'page': page,
          'limit': 20,
          'status': ?status,
        });
        return parsePaged(res.data, (j) {
          String? s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
          String? who(Object? u) => u is Map<String, dynamic> ? s(u['displayName']) ?? s(u['firstName']) ?? s(u['userName']) : null;
          final target = j['target'];
          final reporter = j['reporter'];
          return StudentReport(
            id: '${j['id']}',
            reason: s(j['reason']) ?? 'other',
            status: s(j['status']) ?? 'open',
            reporter: who(reporter),
            reporterId: reporter is Map<String, dynamic> ? s('${reporter['id']}') : null,
            target: who(target),
            targetUserId: target is Map<String, dynamic> ? s('${target['id']}') : null,
            messagePreview: s(j['messagePreview']),
            messageThreadId: j['messageThreadId'] == null ? null : '${j['messageThreadId']}',
            adminNote: s(j['adminNote']),
            createdAt: parseServerDate(s(j['createdAt'])),
          );
        });
      });

  Future<void> resolveReport(String id, {required bool dismiss, String? note, bool deactivateTarget = false}) =>
      guardApi(() async {
        await _dio.patch<Object?>('$_base/reports/${Uri.encodeComponent(id)}', data: {
          'status': dismiss ? 'dismissed' : 'reviewed',
          if (note != null && note.trim().isNotEmpty) 'adminNote': note.trim(),
          'deactivateTarget': deactivateTarget,
        });
      });
}

final adminStudentsRepositoryProvider = Provider<AdminStudentsRepository>((ref) {
  return AdminStudentsRepository(ref.watch(dioProvider));
});
