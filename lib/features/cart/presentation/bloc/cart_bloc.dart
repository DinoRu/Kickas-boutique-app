import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/error/app_exception.dart';
import '../../domain/entities/cart.dart';
import '../../domain/repositories/cart_repository.dart';

part 'cart_event.dart';
part 'cart_state.dart';

/// Panier global (pastille de l'onglet, fiche produit, écran panier).
/// Les mutations passent une par une (`sequential`) : l'ordre des clics est respecté.
class CartBloc extends Bloc<CartEvent, CartState> {
  CartBloc(this._repository) : super(const CartState()) {
    on<CartLoaded>(_onLoaded, transformer: droppable());
    on<CartItemAdded>(_onAdded, transformer: sequential());
    on<CartQuantityChanged>(_onQuantity, transformer: sequential());
    on<CartItemRemoved>(_onRemoved, transformer: sequential());
    on<CartReset>((_, emit) => emit(const CartState()));
    on<CartLineToggled>((e, emit) {
      final next = {...state.deselected};
      if (!next.remove(e.itemId)) next.add(e.itemId);
      emit(state.copyWith(deselected: next));
    });
    on<CartAllToggled>(
      (e, emit) => emit(state.copyWith(deselected: e.selected ? {} : {for (final l in state.cart.lines) l.itemId})),
    );
    on<CartSelectedRemoved>(_onSelectedRemoved, transformer: sequential());
  }

  final CartRepository _repository;
  int _seq = 0;

  CartNotice _notice(String m, {bool error = false}) => CartNotice(m, isError: error, seq: ++_seq);

  Future<void> _onLoaded(CartLoaded e, Emitter<CartState> emit) async {
    if (state.status == LoadStatus.initial) emit(state.copyWith(status: LoadStatus.loading));
    try {
      final cart = await _repository.fetch();
      emit(state.copyWith(status: LoadStatus.success, cart: cart, deselected: _prune(state.deselected, cart)));
    } on AppException catch (err) {
      emit(state.copyWith(status: LoadStatus.failure, notice: _notice(err.message, error: true)));
    }
  }

  Future<void> _onAdded(CartItemAdded e, Emitter<CartState> emit) =>
      _mutate(emit, e.itemId, () => _repository.add(e.itemId, e.quantity), success: 'Ajouté au panier');

  Future<void> _onQuantity(CartQuantityChanged e, Emitter<CartState> emit) => e.quantity <= 0
      ? _mutate(emit, e.itemId, () => _repository.remove(e.itemId))
      : _mutate(emit, e.itemId, () => _repository.setQuantity(e.itemId, e.quantity));

  Future<void> _onRemoved(CartItemRemoved e, Emitter<CartState> emit) =>
      _mutate(emit, e.itemId, () => _repository.remove(e.itemId), success: 'Article retiré');

  Future<void> _onSelectedRemoved(CartSelectedRemoved e, Emitter<CartState> emit) async {
    final ids = [for (final l in state.selectedLines) l.itemId];
    if (ids.isEmpty) return;
    emit(state.copyWith(busyItems: {...state.busyItems, ...ids}));
    var cart = state.cart;
    try {
      for (final id in ids) {
        cart = await _repository.remove(id);
      }
      emit(
        state.copyWith(
          status: LoadStatus.success,
          cart: cart,
          busyItems: {...state.busyItems}..removeAll(ids),
          deselected: _prune(state.deselected, cart),
        ),
      );
    } on AppException catch (err) {
      emit(
        state.copyWith(
          cart: cart,
          busyItems: {...state.busyItems}..removeAll(ids),
          notice: _notice(err.message, error: true),
        ),
      );
    }
  }

  /// Oublie les articles décochés qui ne sont plus dans le panier.
  Set<String> _prune(Set<String> deselected, Cart cart) {
    final ids = {for (final l in cart.lines) l.itemId};
    return deselected.where(ids.contains).toSet();
  }

  Future<void> _mutate(Emitter<CartState> emit, String itemId, Future<Cart> Function() call, {String? success}) async {
    emit(state.copyWith(busyItems: {...state.busyItems, itemId}));
    try {
      final cart = await call();
      emit(
        state.copyWith(
          status: LoadStatus.success,
          cart: cart,
          busyItems: {...state.busyItems}..remove(itemId),
          notice: success != null ? _notice(success) : null,
          deselected: _prune(state.deselected, cart),
        ),
      );
    } on AppException catch (err) {
      emit(state.copyWith(busyItems: {...state.busyItems}..remove(itemId), notice: _notice(err.message, error: true)));
    }
  }
}
