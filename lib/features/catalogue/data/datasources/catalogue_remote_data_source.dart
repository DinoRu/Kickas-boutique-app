import '../../../../core/network/api_client.dart';

class CatalogueRemoteDataSource {
  CatalogueRemoteDataSource(this._api);

  final ApiClient _api;

  Future<Json> facets() => _api.get<Json>('/shop/facets');

  Future<Json> products(Map<String, dynamic> query) => _api.get<Json>('/shop/products', query: query);

  Future<List<dynamic>> modelCategories(String modelId) => _api.get<List<dynamic>>('/shop/models/$modelId/categories');

  Future<Json> product(String id) => _api.get<Json>('/shop/products/$id');

  /// Lecture d'un VIN (marque, pays, année, modèles de la marque).
  Future<Json> vin(String vin) => _api.get<Json>('/shop/vin/${Uri.encodeComponent(vin)}');

  Future<Json> reviews(String id, int limit) =>
      _api.get<Json>('/shop/products/$id/reviews', query: {'limit': limit, 'sort': 'recent'});
}
