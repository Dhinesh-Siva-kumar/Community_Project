import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_endpoints.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/json_utils.dart';
import '../../../core/utils/date_utils.dart';
import '../domain/notifications_repository.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  NotificationsRepositoryImpl(this._dio);

  final Dio _dio;

  static const pageSize = 20;

  @override
  Future<int> getUnreadCount() => guardApi(() async {
        final res = await _dio.get<Object?>(ApiEndpoints.notificationsUnreadCount);
        return parseCount(res.data);
      });

  @override
  Future<Paged<AppNotification>> list({int page = 1}) => guardApi(() async {
        final res = await _dio.get<Object?>(
          ApiEndpoints.notifications,
          queryParameters: {'page': page, 'limit': pageSize},
        );
        return parsePaged(res.data, _fromJson);
      });

  @override
  Future<void> markRead(String id) => guardApi(() async {
        await _dio.put<Object?>(ApiEndpoints.notificationRead(id));
      });

  @override
  Future<void> markAllRead() => guardApi(() async {
        await _dio.put<Object?>(ApiEndpoints.notificationsReadAll);
      });

  static AppNotification _fromJson(Map<String, dynamic> j) {
    final count = j['count'];
    return AppNotification(
      id: j['id'] as String,
      type: j['type'] as String? ?? '',
      message: j['message'] as String? ?? '',
      isRead: j['isRead'] == true || j['is_read'] == true,
      count: count is num ? count.toInt() : 1,
      relatedEntityId: j['relatedEntityId'] as String?,
      createdAt: parseServerDate(j['createdAt'] as String?),
    );
  }
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>((ref) {
  return NotificationsRepositoryImpl(ref.watch(dioProvider));
});
