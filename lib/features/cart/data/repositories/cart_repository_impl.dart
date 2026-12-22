import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/entities/cart.dart';
import '../../domain/entities/checkout.dart';
import '../../domain/guest_cart_store.dart';
import '../../domain/repositories/cart_repository.dart';
import '../datasources/cart_remote_data_source.dart';
import '../models/cart_mappers.dart';

/// Client : panier du compte, sur le serveur. Visiteur : pièces et quantités gardées sur le téléphone ;
/// prix, stock et totaux viennent toujours du serveur.
class CartRepositoryImpl implements CartRepository {
  CartRepositoryImpl(this._remote, this._tokens, this._guest);

  final CartRemoteDataSource _remote;
  final TokenStorage _tokens;
  final GuestCartStore _guest;

  /// Limite du serveur pour le panier d'un visiteur.
  static const guestMaxLines = 100;

  Future<bool> get _signedIn async => await _tokens.read() != null;

  @override
  Future<Cart> fetch() async {
    final lines = await _guest.read();
    if (!await _signedIn) return _saveGuest(lines);
    if (lines.isNotEmpty) {
      // Vient de se connecter : ce qu'il avait choisi sans compte rejoint son panier.
      try {
        final cart = CartMappers.cart(await _remote.merge(lines));
        await _guest.write({});
        return cart;
      } on AppException {
        // Les articles restent sur le téléphone : nouvel essai au prochain chargement.
      }
    }
    return CartMappers.cart(await _remote.fetch());
  }

  @override
  Future<Cart> add(String itemId, int quantity) async {
    if (await _signedIn) return CartMappers.cart(await _remote.add(itemId, quantity));
    final lines = await _guest.read();
    return _setGuest(lines, itemId, (lines[itemId] ?? 0) + quantity);
  }

  @override
  Future<Cart> setQuantity(String itemId, int quantity) async {
    if (await _signedIn) return CartMappers.cart(await _remote.setQuantity(itemId, quantity));
    return _setGuest(await _guest.read(), itemId, quantity);
  }

  @override
  Future<Cart> remove(String itemId) async {
    if (await _signedIn) return CartMappers.cart(await _remote.remove(itemId));
    return _saveGuest((await _guest.read())..remove(itemId));
  }

  @override
  Future<void> clear() async => await _signedIn ? _remote.clear() : _guest.write({});

  Future<Cart> _setGuest(Map<String, int> lines, String itemId, int quantity) async {
    if (!lines.containsKey(itemId) && lines.length >= guestMaxLines) {
      throw const AppException('Votre panier est plein : connectez-vous pour ajouter d\'autres pièces.');
    }
    return _saveGuest({...lines, itemId: quantity}, changed: itemId);
  }

  /// Fait calculer le panier par le serveur puis l'enregistre. Une quantité refusée n'est pas gardée.
  Future<Cart> _saveGuest(Map<String, int> lines, {String? changed}) async {
    final cart = CartMappers.cart(await _remote.preview(lines));
    if (changed != null) {
      final line = cart.lines.where((l) => l.itemId == changed).firstOrNull;
      if (line == null) throw const AppException('Produit introuvable.');
      if (line.issue != null) throw AppException('${line.issue} Pour plus, écrivez à l\'équipe Kickas.');
    }
    await _guest.write({for (final l in cart.lines) l.itemId: l.quantity});
    return cart;
  }

  @override
  Future<List<PickupPoint>> pickupPoints() async =>
      (await _remote.pickupPoints()).cast<Json>().map(CartMappers.pickupPoint).toList();

  @override
  Future<List<DeliveryAddress>> addresses() async =>
      await _signedIn ? (await _remote.addresses()).cast<Json>().map(CartMappers.address).toList() : const [];

  @override
  Future<PlacedOrder> checkout(CheckoutInput input, {List<String>? itemIds}) async {
    final j = await _remote.checkout({...input.toJson(), 'item_ids': ?itemIds});
    return PlacedOrder(id: j['id'] as String, orderNumber: j['order_number'] as String);
  }

  @override
  Future<PlacedOrder> buyNow(String itemId, int quantity, CheckoutInput input) async {
    final j = await _remote.buyNow({...input.toJson(), 'item_id': itemId, 'quantity': quantity});
    return PlacedOrder(id: j['id'] as String, orderNumber: j['order_number'] as String);
  }
}
