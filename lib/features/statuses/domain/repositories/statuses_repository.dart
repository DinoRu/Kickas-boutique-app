import '../entities/shop_status.dart';

abstract interface class StatusesRepository {
  /// Statuts en ligne, les non vus d'abord.
  Future<List<ShopStatus>> active();

  Future<void> record(String statusId, StatusEvent event);
}
