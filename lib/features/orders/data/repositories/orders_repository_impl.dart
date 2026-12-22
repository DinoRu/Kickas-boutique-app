import '../../../../core/storage/token_storage.dart';
import '../../../../core/utils/paged.dart';
import '../../domain/entities/order.dart';
import '../../domain/repositories/orders_repository.dart';
import '../datasources/orders_remote_data_source.dart';
import '../models/order_mapper.dart';

class OrdersRepositoryImpl implements OrdersRepository {
  OrdersRepositoryImpl(this._remote, this._tokens);

  final OrdersRemoteDataSource _remote;
  final TokenStorage _tokens;

  @override
  Future<Paged<Order>> list({int page = 1, int limit = 20}) async {
    // Visiteur sans compte : aucune commande à demander.
    if (await _tokens.read() == null) return const Paged(items: [], total: 0, page: 1, pages: 1);
    return Paged.fromJson(await _remote.list(page, limit), OrderMapper.order);
  }

  @override
  Future<Order> get(String id) async => OrderMapper.order(await _remote.get(id));

  @override
  Future<Order> cancel(String id) async => OrderMapper.order(await _remote.cancel(id));

  @override
  Future<Order> confirmReceived(String id) async => OrderMapper.order(await _remote.received(id));

  @override
  Future<PaymentSession> startPayment(String id, {String? operator}) async {
    final j = await _remote.pay(id, operator);
    return PaymentSession(url: j['payment_url'] as String, transactionId: j['transaction_id'] as String);
  }

  @override
  Future<Order> refreshPayment(String id) async => OrderMapper.order(await _remote.refreshPayment(id));

  @override
  Future<Order> simulatePayment(String transactionId, String outcome) async =>
      OrderMapper.order(await _remote.simulate(transactionId, outcome));
}
