import '../../../core/network/api_client.dart';
import '../../../core/utils/paged.dart';
import '../../catalogue/data/models/catalogue_mappers.dart';
import '../../catalogue/domain/entities/product.dart';
import '../domain/watch_repository.dart';

class WatchRepositoryImpl implements WatchRepository {
  WatchRepositoryImpl(this._api);

  final ApiClient _api;

  @override
  Future<({Set<String> favorites, Set<String> stockAlerts})> watched() async {
    final j = await _api.get<Json>('/shop/watched');
    Set<String> ids(String key) => (j[key] as List? ?? const []).cast<String>().toSet();
    return (favorites: ids('favorites'), stockAlerts: ids('stock_alerts'));
  }

  @override
  Future<Paged<Product>> favorites({int page = 1, int limit = 20}) async => Paged.fromJson(
    await _api.get<Json>('/shop/favorites', query: {'page': page, 'limit': limit}),
    CatalogueMappers.product,
  );

  @override
  Future<void> setFavorite(String productId, bool on) => _set('/shop/favorites/$productId', on);

  @override
  Future<void> setStockAlert(String productId, bool on) => _set('/shop/stock-alerts/$productId', on);

  Future<void> _set(String path, bool on) => on ? _api.put<dynamic>(path) : _api.delete<dynamic>(path);
}
