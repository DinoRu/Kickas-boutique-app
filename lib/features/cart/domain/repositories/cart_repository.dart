import '../entities/cart.dart';
import '../entities/checkout.dart';

abstract interface class CartRepository {
  Future<Cart> fetch();
  Future<Cart> add(String itemId, int quantity);
  Future<Cart> setQuantity(String itemId, int quantity);
  Future<Cart> remove(String itemId);
  Future<void> clear();

  Future<List<PickupPoint>> pickupPoints();
  Future<List<DeliveryAddress>> addresses();

  /// [itemIds] : seulement ces articles du panier (les autres y restent) ; `null` = tout le panier.
  Future<PlacedOrder> checkout(CheckoutInput input, {List<String>? itemIds});

  /// Commande immédiate d'une seule pièce ; le panier reste intact.
  Future<PlacedOrder> buyNow(String itemId, int quantity, CheckoutInput input);
}
