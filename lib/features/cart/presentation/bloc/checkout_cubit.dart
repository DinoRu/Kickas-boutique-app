import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/error/app_exception.dart';
import '../../domain/entities/checkout.dart';
import '../../domain/repositories/cart_repository.dart';

class CheckoutState extends Equatable {
  const CheckoutState({
    this.status = LoadStatus.initial,
    this.pickupPoints = const [],
    this.addresses = const [],
    this.fulfillment = Fulfillment.delivery,
    this.paymentMethod = PaymentMethod.mobileMoney,
    this.operator = PaymentOperator.wave,
    this.pickupPointId,
    this.addressId,
    this.submitting = false,
    this.placed,
    this.error,
  });

  final LoadStatus status;
  final List<PickupPoint> pickupPoints;
  final List<DeliveryAddress> addresses;
  final Fulfillment fulfillment;
  final PaymentMethod paymentMethod;
  final PaymentOperator? operator;
  final String? pickupPointId;
  final String? addressId;
  final bool submitting;
  final PlacedOrder? placed;
  final String? error;

  PickupPoint? get pickupPoint => pickupPoints.where((p) => p.id == pickupPointId).firstOrNull;

  /// Espèces au retrait : seulement dans un point relais qui les accepte.
  bool get cashAtPickupAllowed => fulfillment == Fulfillment.pickup && (pickupPoint?.acceptsCash ?? false);

  /// Espèces à la livraison : remises au livreur.
  bool get cashOnDeliveryAllowed => fulfillment == Fulfillment.delivery;

  /// Paiement en espèces possible pour le mode de réception choisi.
  bool get cashAllowed => cashAtPickupAllowed || cashOnDeliveryAllowed;

  /// Raison pour laquelle la commande ne peut pas encore être passée.
  String? get blocker {
    if (fulfillment == Fulfillment.delivery && addressId == null) {
      return 'Ajoutez une adresse de livraison, ou choisissez le retrait.';
    }
    if (fulfillment == Fulfillment.pickup && pickupPointId == null) return 'Choisissez un point de retrait.';
    if (paymentMethod == PaymentMethod.mobileMoney && operator == null) {
      return 'Choisissez votre opérateur Mobile Money.';
    }
    return null;
  }

  CheckoutState copyWith({
    LoadStatus? status,
    List<PickupPoint>? pickupPoints,
    List<DeliveryAddress>? addresses,
    Fulfillment? fulfillment,
    PaymentMethod? paymentMethod,
    PaymentOperator? operator,
    String? pickupPointId,
    String? addressId,
    bool? submitting,
    PlacedOrder? placed,
    String? error,
  }) => CheckoutState(
    status: status ?? this.status,
    pickupPoints: pickupPoints ?? this.pickupPoints,
    addresses: addresses ?? this.addresses,
    fulfillment: fulfillment ?? this.fulfillment,
    paymentMethod: paymentMethod ?? this.paymentMethod,
    operator: operator ?? this.operator,
    pickupPointId: pickupPointId ?? this.pickupPointId,
    addressId: addressId ?? this.addressId,
    submitting: submitting ?? this.submitting,
    placed: placed ?? this.placed,
    error: error,
  );

  @override
  List<Object?> get props => [
    status,
    pickupPoints,
    addresses,
    fulfillment,
    paymentMethod,
    operator,
    pickupPointId,
    addressId,
    submitting,
    placed,
    error,
  ];
}

/// Validation d'une commande : le panier entier, ou une seule pièce en
/// « Acheter maintenant » ([buyNow]), qui ne touche pas au panier.
class CheckoutCubit extends Cubit<CheckoutState> {
  CheckoutCubit(this._repository, {this.buyNow, this.itemIds}) : super(const CheckoutState());

  final CartRepository _repository;
  final BuyNowItem? buyNow;

  /// Articles cochés dans le panier ; `null` = tout le panier.
  final List<String>? itemIds;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading));
    try {
      final results = await Future.wait<Object>([_repository.pickupPoints(), _repository.addresses()]);
      final points = results[0] as List<PickupPoint>;
      final addresses = results[1] as List<DeliveryAddress>;
      final def = addresses.where((a) => a.isDefault).firstOrNull ?? addresses.firstOrNull;
      emit(
        state.copyWith(
          status: LoadStatus.success,
          pickupPoints: points,
          addresses: addresses,
          addressId: def?.id,
          pickupPointId: points.firstOrNull?.id,
        ),
      );
    } on AppException catch (e) {
      emit(state.copyWith(status: LoadStatus.failure, error: e.message));
    } catch (_) {
      // Réponse inattendue : on montre une erreur avec « Réessayer » plutôt qu'un chargement sans fin.
      emit(state.copyWith(status: LoadStatus.failure, error: 'Impossible de charger la validation. Réessayez.'));
    }
  }

  void setFulfillment(Fulfillment f) {
    var next = state.copyWith(fulfillment: f);
    if (!next.cashAllowed && next.paymentMethod == PaymentMethod.cash) {
      next = next.copyWith(paymentMethod: PaymentMethod.mobileMoney);
    }
    emit(next);
  }

  void setPickupPoint(String id) {
    var next = state.copyWith(pickupPointId: id);
    if (!next.cashAllowed && next.paymentMethod == PaymentMethod.cash) {
      next = next.copyWith(paymentMethod: PaymentMethod.mobileMoney);
    }
    emit(next);
  }

  void setAddress(String id) => emit(state.copyWith(addressId: id));

  /// Liste à jour après l'ajout d'une adresse depuis la validation : la nouvelle est choisie.
  void addressesUpdated(List<DeliveryAddress> list) {
    if (list.isEmpty) return;
    final known = state.addresses.map((a) => a.id).toSet();
    final added = list.where((a) => !known.contains(a.id)).firstOrNull;
    final pick = added ?? list.where((a) => a.isDefault).firstOrNull ?? list.first;
    emit(state.copyWith(addresses: list, addressId: pick.id, fulfillment: Fulfillment.delivery));
  }

  void setPaymentMethod(PaymentMethod m) => emit(state.copyWith(paymentMethod: m));
  void setOperator(PaymentOperator o) => emit(state.copyWith(operator: o));

  Future<void> submit({String? notes}) async {
    if (state.blocker != null || state.submitting) return;
    emit(state.copyWith(submitting: true));
    try {
      final input = CheckoutInput(
        fulfillment: state.fulfillment,
        paymentMethod: state.paymentMethod,
        paymentOperator: state.paymentMethod == PaymentMethod.mobileMoney ? state.operator : null,
        pickupPointId: state.pickupPointId,
        addressId: state.addressId,
        notes: notes,
      );
      final item = buyNow;
      final placed = item == null
          ? await _repository.checkout(input, itemIds: itemIds)
          : await _repository.buyNow(item.productId, item.quantity, input);
      emit(state.copyWith(submitting: false, placed: placed));
    } on AppException catch (e) {
      emit(state.copyWith(submitting: false, error: e.message));
    } catch (_) {
      emit(state.copyWith(submitting: false, error: 'La commande n\'a pas pu être envoyée. Réessayez.'));
    }
  }
}
