import '../../../../core/utils/paged.dart';
import '../entities/app_notification.dart';

abstract interface class NotificationsRepository {
  Future<Paged<AppNotification>> list({int page = 1, int limit = 20});
  Future<int> unreadCount();
  Future<void> markRead(String id);
  Future<void> markAllRead();
}
