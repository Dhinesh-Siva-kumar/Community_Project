import '../../../core/network/json_utils.dart';

/// One notification (`toClientNotification` in backend notifications.service.ts).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.message,
    this.isRead = false,
    this.count = 1,
    this.relatedEntityId,
    this.createdAt,
  });

  final String id;
  final String type;
  final String message;
  final bool isRead;

  /// How many events were folded into this row (likes, comments, …).
  final int count;

  /// Post / community / … id the notification is about, when there is one.
  final String? relatedEntityId;
  final DateTime? createdAt;

  AppNotification markedRead() => AppNotification(
        id: id,
        type: type,
        message: message,
        isRead: true,
        count: count,
        relatedEntityId: relatedEntityId,
        createdAt: createdAt,
      );
}

/// The signed-in user's notifications. Every method throws `ApiException`.
abstract interface class NotificationsRepository {
  Future<int> getUnreadCount();

  /// Newest first.
  Future<Paged<AppNotification>> list({int page = 1});

  Future<void> markRead(String id);

  Future<void> markAllRead();
}
