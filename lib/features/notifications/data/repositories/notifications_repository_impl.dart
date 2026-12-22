import '../../../../core/network/api_client.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/paged.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../datasources/notifications_remote_data_source.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  NotificationsRepositoryImpl(this._remote);

  final NotificationsRemoteDataSource _remote;

  static AppNotification _map(Json j) => AppNotification(
    id: j['id'] as String,
    kind: NotificationKind.parse(j['type'] as String?),
    title: j['title'] as String? ?? '',
    body: j['body'] as String? ?? '',
    route: j['route'] as String?,
    readAt: Fmt.parseDate(j['read_at'] as String?),
    createdAt: Fmt.parseDate(j['created_at'] as String?),
  );

  @override
  Future<Paged<AppNotification>> list({int page = 1, int limit = 20}) async =>
      Paged.fromJson(await _remote.list(page, limit), _map);

  @override
  Future<int> unreadCount() async => (await _remote.unreadCount())['unread'] as int? ?? 0;

  @override
  Future<void> markRead(String id) => _remote.markRead(id);

  @override
  Future<void> markAllRead() => _remote.markAllRead();
}
