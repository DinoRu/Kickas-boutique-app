import 'package:equatable/equatable.dart';

class CartLine extends Equatable {
  const CartLine({
    required this.itemId,
    required this.reference,
    required this.designation,
    this.thumbnailUrl,
    this.unitPrice,
    required this.quantity,
    this.lineTotal,
    this.stockQuantity = 0,
    this.deliveryDays,
    this.available = true,
    this.issue,
    this.listUnitPrice,
    this.nextTierMinQty,
    this.nextTierPriceTtc,
    this.backorderQuantity = 0,
  });

  final String itemId;
  final String reference;
  final String designation;
  final String? thumbnailUrl;

  /// Prix TTC (taxes comprises), comme tous les montants montrés au client.
  final num? unitPrice;
  final int quantity;
  final num? lineTotal;
  final int stockQuantity;
  final int? deliveryDays;
  final bool available;
  final String? issue;

  /// Prix public TTC quand un prix pro s'applique.
  final num? listUnitPrice;

  /// Prochain palier pro : en commander davantage fait baisser le prix.
  final int? nextTierMinQty;
  final num? nextTierPriceTtc;

  /// Pré-commande : pièces au-delà du stock, commandées chez le fournisseur.
  final int backorderQuantity;

  @override
  List<Object?> get props => [itemId, quantity, unitPrice, lineTotal, available, issue, backorderQuantity];
}

class Cart extends Equatable {
  const Cart({
    this.lines = const [],
    this.itemCount = 0,
    this.totalHt = 0,
    this.vat = 0,
    this.totalTtc = 0,
    this.estimatedDeliveryDays,
    this.canCheckout = false,
    this.isPro = false,
    this.proSavingsTtc = 0,
  });

  static const empty = Cart();

  final List<CartLine> lines;
  final int itemCount;
  final num totalHt;
  final num vat;
  final num totalTtc;
  final int? estimatedDeliveryDays;
  final bool canCheckout;
  final bool isPro;
  final num proSavingsTtc;

  bool get isEmpty => lines.isEmpty;

  int quantityOf(String itemId) => lines.where((l) => l.itemId == itemId).fold(0, (_, l) => l.quantity);

  @override
  List<Object?> get props => [lines, itemCount, totalHt, vat, totalTtc, canCheckout, isPro, proSavingsTtc];
}
