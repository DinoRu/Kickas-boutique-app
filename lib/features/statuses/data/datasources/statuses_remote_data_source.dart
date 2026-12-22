import '../../../../core/network/api_client.dart';

class StatusesRemoteDataSource {
  StatusesRemoteDataSource(this._api);

  final ApiClient _api;

  Future<List<dynamic>> active() => _api.get<List<dynamic>>('/shop/statuses');
  Future<void> record(String id, String kind) => _api.post<dynamic>('/shop/statuses/$id/events', data: {'kind': kind});
}
