import '../../../core/utils/paged.dart';
import '../../catalogue/domain/entities/product.dart';

/// Pièces suivies par le client : favoris (alerte si le prix baisse) et « Prévenez-moi » (retour en stock).
abstract interface class WatchRepository {
  /// Identifiants des pièces suivies.
  Future<({Set<String> favorites, Set<String> stockAlerts})> watched();
  Future<Paged<Product>> favorites({int page = 1, int limit = 20});
  Future<void> setFavorite(String productId, bool on);

  /// Une seule notification, au retour en stock ; l'alerte s'efface ensuite d'elle-même.
  Future<void> setStockAlert(String productId, bool on);
}
