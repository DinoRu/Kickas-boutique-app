import '../../../../core/network/api_client.dart';

class CartRemoteDataSource {
  CartRemoteDataSource(this._api);

  final ApiClient _api;

  Future<Json> fetch() => _api.get<Json>('/shop/cart');
  Future<Json> preview(Map<String, int> lines) => _api.post<Json>('/shop/cart/preview', data: _lines(lines));
  Future<Json> merge(Map<String, int> lines) => _api.post<Json>('/shop/cart/merge', data: _lines(lines));

  static Json _lines(Map<String, int> lines) => {
    'lines': [
      for (final l in lines.entries) {'item_id': l.key, 'quantity': l.value},
    ],
  };

  Future<Json> add(String itemId, int qty) =>
      _api.post<Json>('/shop/cart/items', data: {'item_id': itemId, 'quantity': qty});
  Future<Json> setQuantity(String itemId, int qty) =>
      _api.put<Json>('/shop/cart/items/$itemId', data: {'quantity': qty});
  Future<Json> remove(String itemId) => _api.delete<Json>('/shop/cart/items/$itemId');
  Future<void> clear() => _api.delete<dynamic>('/shop/cart');
  Future<List<dynamic>> pickupPoints() => _api.get<List<dynamic>>('/shop/pickup-points');
  Future<List<dynamic>> addresses() => _api.get<List<dynamic>>('/shop/profile/addresses');
  Future<Json> checkout(Json body) => _api.post<Json>('/shop/cart/checkout', data: body);
  Future<Json> buyNow(Json body) => _api.post<Json>('/shop/buy-now', data: body);
}
