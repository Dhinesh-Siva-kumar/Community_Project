/// Notifications (only the unread badge in this phase). Throws `ApiException`.
abstract interface class NotificationsRepository {
  Future<int> getUnreadCount();
}
