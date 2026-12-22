import '../../../../core/utils/paged.dart';
import '../entities/order.dart';

abstract interface class OrdersRepository {
  Future<Paged<Order>> list({int page = 1, int limit = 20});
  Future<Order> get(String id);
  Future<Order> cancel(String id);
  Future<Order> confirmReceived(String id);
  Future<PaymentSession> startPayment(String id, {String? operator});

  /// Relit le statut du paiement chez l'agrégateur (après retour de la page de paiement).
  Future<Order> refreshPayment(String id);

  /// Mode test du serveur : `success`, `failure` ou `cancel`.
  Future<Order> simulatePayment(String transactionId, String outcome);
}
