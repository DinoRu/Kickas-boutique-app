import 'package:equatable/equatable.dart';

enum Fulfillment {
  delivery('delivery', 'Livraison'),
  pickup('pickup', 'Retrait en point relais');

  const Fulfillment(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

enum PaymentMethod {
  mobileMoney('mobile_money', 'Mobile Money'),
  cash('cash', 'Espèces (au retrait ou à la livraison)');

  const PaymentMethod(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

enum PaymentOperator {
  wave('wave', 'Wave'),
  orange('orange', 'Orange Money');

  const PaymentOperator(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

class PickupPoint extends Equatable {
  const PickupPoint({
    required this.id,
    required this.name,
    required this.city,
    this.area,
    this.address,
    this.openingHours,
    this.acceptsCash = false,
  });

  final String id;
  final String name;
  final String city;
  final String? area;
  final String? address;
  final String? openingHours;
  final bool acceptsCash;

  @override
  List<Object?> get props => [id];
}

class DeliveryAddress extends Equatable {
  const DeliveryAddress({
    required this.id,
    required this.label,
    required this.recipient,
    required this.phone,
    required this.city,
    required this.area,
    this.details,
    this.isDefault = false,
  });

  final String id;
  final String label;
  final String recipient;
  final String phone;
  final String city;
  final String area;
  final String? details;
  final bool isDefault;

  String get oneLine => [area, city, details].whereType<String>().where((s) => s.isNotEmpty).join(', ');

  @override
  List<Object?> get props => [id];
}

class CheckoutInput {
  const CheckoutInput({
    required this.fulfillment,
    required this.paymentMethod,
    this.paymentOperator,
    this.pickupPointId,
    this.addressId,
    this.notes,
  });

  final Fulfillment fulfillment;
  final PaymentMethod paymentMethod;
  final PaymentOperator? paymentOperator;
  final String? pickupPointId;
  final String? addressId;
  final String? notes;

  Map<String, dynamic> toJson() => {
    'fulfillment': fulfillment.apiValue,
    'payment_method': paymentMethod.apiValue,
    'payment_operator': paymentOperator?.apiValue,
    'pickup_point_id': fulfillment == Fulfillment.pickup ? pickupPointId : null,
    'address_id': fulfillment == Fulfillment.delivery ? addressId : null,
    'notes': (notes?.trim().isEmpty ?? true) ? null : notes!.trim(),
  };
}

/// Pièce achetée directement depuis la fiche (« Acheter maintenant ») :
/// la commande ne contient qu'elle et le panier n'est pas modifié.
class BuyNowItem extends Equatable {
  const BuyNowItem({
    required this.productId,
    required this.quantity,
    this.designation,
    this.reference,
    this.thumbnailUrl,
    this.unitPriceTtc,
  });

  final String productId;
  final int quantity;

  // Récapitulatif affiché (repris de la fiche ; le serveur recalcule le prix).
  final String? designation;
  final String? reference;
  final String? thumbnailUrl;
  final num? unitPriceTtc;

  num? get totalTtc => unitPriceTtc == null ? null : unitPriceTtc! * quantity;

  @override
  List<Object?> get props => [productId, quantity, unitPriceTtc];
}

/// Commande créée par la validation du panier.
class PlacedOrder extends Equatable {
  const PlacedOrder({required this.id, required this.orderNumber});

  final String id;
  final String orderNumber;

  @override
  List<Object?> get props => [id, orderNumber];
}
