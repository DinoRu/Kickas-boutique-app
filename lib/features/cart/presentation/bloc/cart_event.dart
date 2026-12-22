part of 'cart_bloc.dart';

sealed class CartEvent extends Equatable {
  const CartEvent();

  @override
  List<Object?> get props => [];
}

final class CartLoaded extends CartEvent {
  const CartLoaded();
}

final class CartItemAdded extends CartEvent {
  const CartItemAdded(this.itemId, {this.quantity = 1});

  final String itemId;
  final int quantity;

  @override
  List<Object?> get props => [itemId, quantity];
}

final class CartQuantityChanged extends CartEvent {
  const CartQuantityChanged(this.itemId, this.quantity);

  final String itemId;
  final int quantity;

  @override
  List<Object?> get props => [itemId, quantity];
}

final class CartItemRemoved extends CartEvent {
  const CartItemRemoved(this.itemId);

  final String itemId;

  @override
  List<Object?> get props => [itemId];
}

/// Coche / décoche un article (seuls les articles cochés sont commandés).
final class CartLineToggled extends CartEvent {
  const CartLineToggled(this.itemId);

  final String itemId;

  @override
  List<Object?> get props => [itemId];
}

/// « Tout » : coche ou décoche tous les articles.
final class CartAllToggled extends CartEvent {
  const CartAllToggled(this.selected);

  final bool selected;

  @override
  List<Object?> get props => [selected];
}

/// Retire du panier tous les articles cochés.
final class CartSelectedRemoved extends CartEvent {
  const CartSelectedRemoved();
}

/// Déconnexion : on oublie le panier affiché (il reste côté serveur).
final class CartReset extends CartEvent {
  const CartReset();
}
