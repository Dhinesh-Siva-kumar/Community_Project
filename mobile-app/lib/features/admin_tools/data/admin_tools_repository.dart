import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/roles.dart';
import '../../admin_dashboard/data/models/admin_dtos.dart';
import '../../admin_dashboard/domain/entities/admin_entities.dart';
import '../../community/data/models/community_dtos.dart';
import '../../community/domain/entities/community.dart';
import 'user_export.dart' as export_csv;

/// A user row in the admin Users list (`GET /users`).
class AdminUser {
  const AdminUser({
    required this.id,
    required this.userName,
    required this.displayName,
    required this.role,
    this.email,
    this.phoneNo,
    this.avatar,
    this.country,
    this.isTrusted = false,
    this.isBlocked = false,
    this.profileCompletion = 0,
    this.createdAt,
  });

  final String id, userName, displayName, role;
  final String? email, phoneNo, avatar, country;
  final bool isTrusted, isBlocked;
  final int profileCompletion;
  final DateTime? createdAt;

  String get name => displayName.isNotEmpty ? displayName : userName;
  bool get isAdmin => isAdminRole(role);
  bool get isSuperAdmin => role == 'SUPER_ADMIN';

  AdminUser copyWith({bool? isTrusted, bool? isBlocked}) => AdminUser(
        id: id,
        userName: userName,
        displayName: displayName,
        role: role,
        email: email,
        phoneNo: phoneNo,
        avatar: avatar,
        country: country,
        isTrusted: isTrusted ?? this.isTrusted,
        isBlocked: isBlocked ?? this.isBlocked,
        profileCompletion: profileCompletion,
        createdAt: createdAt,
      );
}

/// `GET /users/:id` — the admin user detail page.
class AdminUserDetail {
  const AdminUserDetail({
    required this.user,
    this.whatsappNo,
    this.state,
    this.location,
    this.occupation,
    this.company,
    this.website,
    this.bio,
    this.heardAbout,
    this.isActive = true,
    this.lastActiveAt,
    this.posts = 0,
    this.comments = 0,
    this.communities = 0,
  });

  final AdminUser user;
  final String? whatsappNo, state, location, occupation, company, website, bio;

  /// Registration source code (`heard_about`); null for members who never answered.
  final String? heardAbout;
  final bool isActive;
  final DateTime? lastActiveAt;
  final int posts, comments, communities;
}

/// Fields for `POST /users` (admin creates a member account).
class NewUserInput {
  const NewUserInput({
    required this.userName,
    required this.displayName,
    required this.password,
    this.email,
    this.phoneNo,
    this.countryId,
    this.role = 'USER',
  });

  final String userName, displayName, password;
  final String? email, phoneNo;
  final int? countryId;

  /// `USER` or `ADMIN`; only a Super Admin may create admins (the server checks).
  final String role;

  Map<String, Object> toJson() => {
        'userName': userName.trim(),
        'displayName': displayName.trim(),
        'password': password,
        if (email != null && email!.trim().isNotEmpty) 'email': email!.trim(),
        if (phoneNo != null && phoneNo!.trim().isNotEmpty) 'phoneNo': phoneNo!.trim(),
        'countryId': ?countryId,
        if (role != 'USER') 'role': role,
      };
}

/// Choices for the audit log filters (`GET /audit-logs/facets`).
typedef AuditFacets = ({List<String> actions, List<String> resources, List<AuditActor> actors});

/// One chart series: bucket labels (`YYYY-MM-DD`, `YYYY-MM`, …) and counts.
typedef Series = ({List<String> labels, List<int> data});

/// `GET /analytics/overview` — the web Analytics page.
class AnalyticsOverview {
  const AnalyticsOverview({
    required this.userGrowth,
    required this.jobsPosted,
    required this.businessRegistered,
    required this.posts,
    required this.comments,
    required this.reactions,
    this.activeToday = 0,
    this.activeWeek = 0,
    this.activeMonth = 0,
    this.countries = const [],
    this.jobsActive = 0,
    this.jobsInactive = 0,
    this.businessVerified = 0,
    this.businessActive = 0,
    this.businessTotal = 0,
    this.retentionRate = 0,
    this.retentionEligible = 0,
    this.retentionReturned = 0,
  });

  final Series userGrowth, jobsPosted, businessRegistered, posts, comments, reactions;
  final int activeToday, activeWeek, activeMonth;
  final List<({String country, int count})> countries;
  final int jobsActive, jobsInactive, businessVerified, businessActive, businessTotal;
  final num retentionRate;
  final int retentionEligible, retentionReturned;

  static int sum(Series s) => s.data.fold(0, (a, b) => a + b);
}

/// Filters for the admin community list (same as the web admin page).
class AdminCommunityQuery {
  const AdminCommunityQuery({
    this.search = '',
    this.status,
    this.visibility,
    this.hubOnly = false,
    this.defaultOnly = false,
    this.sortBy = 'joined',
  });

  final String search;

  /// `active`, `inactive`, `PENDING` (pending + needs info) or `NEEDS_INFO`.
  final String? status;

  /// `global` or `private`.
  final String? visibility;
  final bool hubOnly, defaultOnly;

  /// `joined`, `name`, `members` or `posts`.
  final String sortBy;

  AdminCommunityQuery copyWith({
    String? search,
    Object? status = _keep,
    Object? visibility = _keep,
    bool? hubOnly,
    bool? defaultOnly,
    String? sortBy,
  }) =>
      AdminCommunityQuery(
        search: search ?? this.search,
        status: status == _keep ? this.status : status as String?,
        visibility: visibility == _keep ? this.visibility : visibility as String?,
        hubOnly: hubOnly ?? this.hubOnly,
        defaultOnly: defaultOnly ?? this.defaultOnly,
        sortBy: sortBy ?? this.sortBy,
      );

  static const _keep = Object();

  /// Query parameters. Rejected communities are hidden like on the web
  /// (they live in Approval); `status` and `approvalStatus` are exclusive.
  Map<String, Object> toQuery() => {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (status == 'active' || status == 'inactive') 'status': status!,
        if (status == 'PENDING') 'approvalStatus': 'PENDING,NEEDS_INFO',
        if (status == 'NEEDS_INFO') 'approvalStatus': 'NEEDS_INFO',
        if (status == null) 'excludeRejected': 'true',
        'visibility': ?visibility,
        if (hubOnly) 'community_type': 'HUB',
        if (defaultOnly) 'is_default': 'true',
        'sortBy': sortBy,
        'sortDir': sortBy == 'name' ? 'asc' : 'desc',
      };
}

/// Community stat cards: `/communities/analytics` + pending count.
typedef CommunityStats = ({int total, int global, int private, int isDefault, int totalMembers, int pending});

/// Admin console data beyond the dashboard. Every method throws `ApiException`.
abstract interface class AdminToolsRepository {
  /// [status]: `active`, `blocked` or `trusted`. [filters]: `role`, `joined`, `sortBy`, `sortDir`.
  Future<Paged<AdminUser>> users({int page = 1, String? search, String? status, Map<String, String> filters = const {}});

  Future<AdminUserDetail> userDetail(String userId);

  /// Recent admin actions taken on this user.
  Future<List<AuditLogEntry>> userActivity(String userId);

  Future<AdminUser> createUser(NewUserInput input);
  Future<void> resetPassword(String userId, String newPassword);

  /// Soft delete: deactivates and blocks the account.
  Future<void> deleteUser(String userId);

  Future<void> setBlocked(String userId, bool blocked);
  Future<void> setTrusted(String userId, bool trusted);

  /// Promote/demote between USER and ADMIN. Super admin caller only — the
  /// backend rejects this for anyone else, and a super admin target.
  Future<void> setRole(String userId, String role);

  /// Sends an in-app notification to everyone, everyone with [role], or one
  /// user ([userId]). Returns how many people got it.
  Future<int> broadcast({required String type, required String message, String? role, String? userId});

  /// Every user as a UTF-8 CSV file (same columns as the web export).
  Future<({List<int> bytes, int count})> exportUsersCsv();

  /// Every community (admins see all statuses), filtered by [query].
  Future<Paged<Community>> communities({int page = 1, AdminCommunityQuery query = const AdminCommunityQuery()});

  Future<CommunityStats> communityStats();

  /// [filters]: `action`, `resource`, `actorId`, `dateFrom`, `dateTo` (YYYY-MM-DD).
  Future<Paged<AuditLogEntry>> auditLogs({int page = 1, Map<String, String> filters = const {}});

  Future<AuditFacets> auditFacets();

  /// [granularity]: `daily`, `weekly`, `monthly` or `yearly`; dates are YYYY-MM-DD.
  Future<AnalyticsOverview> analytics({String? from, String? to, String granularity = 'daily'});
}

class AdminToolsRepositoryImpl implements AdminToolsRepository {
  AdminToolsRepositoryImpl(this._dio);

  final Dio _dio;

  static const pageSize = 20;

  @override
  Future<Paged<AdminUser>> users({int page = 1, String? search, String? status, Map<String, String> filters = const {}}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>('/users', queryParameters: {
          'page': page,
          'limit': pageSize,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          'status': ?status,
          ...filters,
        });
        return parsePaged(res.data, _user);
      });

  static String _id(String id) => '/users/${Uri.encodeComponent(id)}';

  @override
  Future<AdminUserDetail> userDetail(String userId) => guardApi(() async {
        final j = jsonObject((await _dio.get<Object?>(_id(userId))).data);
        String? s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
        final a = j['activity'] is Map<String, dynamic> ? j['activity'] as Map<String, dynamic> : const <String, dynamic>{};
        int n(String k) => (a[k] as num?)?.toInt() ?? 0;
        return AdminUserDetail(
          user: _user(j),
          whatsappNo: s(j['whatsappNo']),
          state: s(j['state']),
          location: s(j['location']),
          occupation: s(j['occupation']),
          company: s(j['company']),
          website: s(j['website']),
          bio: s(j['bio']),
          heardAbout: s(j['heardAbout']),
          isActive: j['isActive'] != false,
          lastActiveAt: parseServerDate(s(j['lastActiveAt'])),
          posts: n('posts'),
          comments: n('comments'),
          communities: n('communities'),
        );
      });

  @override
  Future<List<AuditLogEntry>> userActivity(String userId) => guardApi(() async {
        final res = await _dio.get<Object?>('/users/audit-logs', queryParameters: {'userId': userId, 'limit': 10});
        return parsePaged(res.data, AuditLogDto.fromJson).items.map((d) => d.toEntity()).toList();
      });

  @override
  Future<AdminUser> createUser(NewUserInput input) => guardApi(() async {
        final res = await _dio.post<Object?>('/users', data: input.toJson());
        return _user(jsonObject(res.data));
      });

  @override
  Future<void> resetPassword(String userId, String newPassword) => guardApi(() async {
        await _dio.post<Object?>('${_id(userId)}/reset-password', data: {'newPassword': newPassword});
      });

  @override
  Future<void> deleteUser(String userId) => guardApi(() async {
        await _dio.delete<Object?>(_id(userId));
      });

  @override
  Future<void> setBlocked(String userId, bool blocked) => guardApi(() async {
        await _dio.put<Object?>('/users/${Uri.encodeComponent(userId)}/${blocked ? 'block' : 'unblock'}');
      });

  @override
  Future<({List<int> bytes, int count})> exportUsersCsv() => export_csv.exportUsersCsv(_dio);

  @override
  Future<int> broadcast({required String type, required String message, String? role, String? userId}) =>
      guardApi(() async {
        final res = await _dio.post<Object?>('/users/broadcast', data: {
          'type': type,
          'message': message.trim(),
          'recipient': userId != null ? 'user' : (role != null ? 'role' : 'all'),
          'role': ?role,
          'userId': ?userId,
        });
        return (jsonObject(res.data)['sent'] as num?)?.toInt() ?? 0;
      });

  @override
  Future<void> setTrusted(String userId, bool trusted) => guardApi(() async {
        await _dio.put<Object?>('/users/${Uri.encodeComponent(userId)}/${trusted ? 'trust' : 'untrust'}');
      });

  @override
  Future<void> setRole(String userId, String role) => guardApi(() async {
        await _dio.put<Object?>('${_id(userId)}/role', data: {'role': role});
      });

  @override
  Future<Paged<Community>> communities({int page = 1, AdminCommunityQuery query = const AdminCommunityQuery()}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>('/communities', queryParameters: {
          'page': page,
          'limit': pageSize,
          ...query.toQuery(),
        });
        return parsePaged(res.data, CommunityDto.fromJson).map((d) => d.toEntity());
      });

  @override
  Future<CommunityStats> communityStats() => guardApi(() async {
        final results = await Future.wait([
          _dio.get<Object?>('/communities/analytics'),
          _dio.get<Object?>('/communities/pending-count'),
        ]);
        final a = jsonObject(results[0].data);
        int n(String k) => (a[k] as num?)?.toInt() ?? 0;
        return (
          total: n('total'),
          global: n('global'),
          private: n('private'),
          isDefault: n('default'),
          totalMembers: n('totalMembers'),
          pending: parseCount(results[1].data),
        );
      });

  @override
  Future<Paged<AuditLogEntry>> auditLogs({int page = 1, Map<String, String> filters = const {}}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(
          '/audit-logs',
          queryParameters: {'page': page, 'limit': pageSize, ...filters},
        );
        return parsePaged(res.data, AuditLogDto.fromJson).map((d) => d.toEntity());
      });

  @override
  Future<AuditFacets> auditFacets() => guardApi(() async {
        final j = jsonObject((await _dio.get<Object?>('/audit-logs/facets')).data);
        List<String> strings(Object? v) => v is List<dynamic> ? [for (final e in v) if (e is String) e] : const [];
        return (
          actions: strings(j['actions']),
          resources: strings(j['resources']),
          actors: [
            if (j['actors'] is List<dynamic>)
              for (final a in j['actors'] as List<dynamic>)
                if (a is Map<String, dynamic> && a['id'] is String)
                  AuditActor(
                    id: a['id'] as String,
                    displayName: a['displayName'] as String? ?? '',
                    userName: a['userName'] as String? ?? '',
                    avatar: a['avatar'] as String?,
                  ),
          ],
        );
      });

  @override
  Future<AnalyticsOverview> analytics({String? from, String? to, String granularity = 'daily'}) => guardApi(() async {
        final j = jsonObject((await _dio.get<Object?>('/analytics/overview', queryParameters: {
          'from': ?from,
          'to': ?to,
          'granularity': granularity,
        })).data);
        Map<String, dynamic> obj(Object? v) => v is Map<String, dynamic> ? v : const {};
        int n(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
        Series series(Object? v) {
          final m = obj(v);
          final labels = m['labels'] is List<dynamic> ? [for (final l in m['labels'] as List<dynamic>) '$l'] : <String>[];
          final data = m['data'] is List<dynamic> ? [for (final d in m['data'] as List<dynamic>) n(d)] : <int>[];
          return (labels: labels, data: data);
        }

        final active = obj(j['activeUsers']);
        final jobs = obj(j['jobActivity']);
        final biz = obj(j['businessGrowth']);
        final eng = obj(j['communityEngagement']);
        final ret = obj(j['retentionRate']);
        return AnalyticsOverview(
          userGrowth: series(j['userGrowth']),
          jobsPosted: series(jobs['posted']),
          businessRegistered: series(biz['registered']),
          posts: series(eng['posts']),
          comments: series(eng['comments']),
          reactions: series(eng['reactions']),
          activeToday: n(active['today']),
          activeWeek: n(active['thisWeek']),
          activeMonth: n(active['thisMonth']),
          countries: [
            if (j['countryDistribution'] is List<dynamic>)
              for (final c in j['countryDistribution'] as List<dynamic>)
                if (c is Map<String, dynamic>) (country: '${c['country'] ?? '—'}', count: n(c['count'])),
          ],
          jobsActive: n(jobs['active']),
          jobsInactive: n(jobs['inactive']),
          businessVerified: n(biz['verified']),
          businessActive: n(biz['active']),
          businessTotal: n(biz['total']),
          retentionRate: ret['rate'] is num ? ret['rate'] as num : 0,
          retentionEligible: n(ret['eligible']),
          retentionReturned: n(ret['returned']),
        );
      });

  static AdminUser _user(Map<String, dynamic> j) {
    String? s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    final completion = j['profileCompletion'];
    return AdminUser(
      id: j['id'] as String,
      userName: j['userName'] as String? ?? '',
      displayName: j['displayName'] as String? ?? '',
      role: j['role'] as String? ?? 'USER',
      email: s(j['email']),
      phoneNo: s(j['phoneNo']),
      avatar: s(j['avatar']),
      country: s(j['country']),
      isTrusted: j['isTrusted'] == true,
      isBlocked: j['isBlocked'] == true,
      profileCompletion: completion is num ? completion.toInt() : 0,
      createdAt: parseServerDate(s(j['createdAt'])),
    );
  }
}

final adminToolsRepositoryProvider = Provider<AdminToolsRepository>((ref) {
  return AdminToolsRepositoryImpl(ref.watch(dioProvider));
});
