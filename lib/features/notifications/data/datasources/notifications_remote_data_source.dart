import '../../../../core/network/api_client.dart';

class NotificationsRemoteDataSource {
  NotificationsRemoteDataSource(this._api);

  final ApiClient _api;

  Future<Json> list(int page, int limit) =>
      _api.get<Json>('/shop/notifications', query: {'page': page, 'limit': limit});
  Future<Json> unreadCount() => _api.get<Json>('/shop/notifications/unread-count');
  Future<void> markRead(String id) => _api.post<dynamic>('/shop/notifications/$id/read');
  Future<void> markAllRead() => _api.post<dynamic>('/shop/notifications/read-all');
}
