import '../../../../core/network/api_client.dart';

class OrdersRemoteDataSource {
  OrdersRemoteDataSource(this._api);

  final ApiClient _api;

  Future<Json> list(int page, int limit) => _api.get<Json>('/shop/orders', query: {'page': page, 'limit': limit});
  Future<Json> get(String id) => _api.get<Json>('/shop/orders/$id');
  Future<Json> cancel(String id) => _api.post<Json>('/shop/orders/$id/cancel', data: const {});
  Future<Json> received(String id) => _api.post<Json>('/shop/orders/$id/received', data: const {});

  /// `app` : le retour de la page de paiement affiche « revenez dans Kickas » (pas la page web du site).
  Future<Json> pay(String id, String? operator) =>
      _api.post<Json>('/shop/orders/$id/pay', data: {'operator': ?operator, 'app': true});

  /// Mode test du serveur (sans agrégateur) : issue simulée d'un paiement.
  Future<Json> simulate(String transactionId, String outcome) =>
      _api.post<Json>('/shop/payments/$transactionId/simulate', data: {'outcome': outcome});
  Future<Json> refreshPayment(String id) => _api.post<Json>('/shop/orders/$id/payment/refresh', data: const {});
}
