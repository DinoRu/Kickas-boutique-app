import '../../../../core/network/api_client.dart';

class VideosRemoteDataSource {
  VideosRemoteDataSource(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> feed(Map<String, dynamic> query) =>
      _api.get<Map<String, dynamic>>('/shop/videos', query: query);
  Future<void> record(String id, String kind) => _api.post<dynamic>('/shop/videos/$id/events', data: {'kind': kind});
  Future<Map<String, dynamic>> like(String id, bool liked) =>
      _api.put<Map<String, dynamic>>('/shop/videos/$id/like', data: {'liked': liked});
}
