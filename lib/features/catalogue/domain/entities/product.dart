import 'package:equatable/equatable.dart';

enum PartCondition {
  newPart('Neuve'),
  used('Occasion'),
  refurbished('Reconditionnée');

  const PartCondition(this.label);
  final String label;

  static PartCondition parse(String? v) => switch (v) {
    'used' => PartCondition.used,
    'refurbished' => PartCondition.refurbished,
    _ => PartCondition.newPart,
  };

  String get apiValue => switch (this) {
    PartCondition.newPart => 'new',
    PartCondition.used => 'used',
    PartCondition.refurbished => 'refurbished',
  };
}

/// Palier de prix pro (comptes pro validés uniquement).
class PriceTier extends Equatable {
  const PriceTier({required this.minQty, this.maxQty, required this.price, required this.priceTtc});

  final int minQty;
  final int? maxQty;
  final num price;
  final num priceTtc;

  @override
  List<Object?> get props => [minQty, maxQty, price, priceTtc];
}

/// Remise pro en % par palier (visible de tous, sans les montants).
class ProDiscount extends Equatable {
  const ProDiscount({required this.minQty, this.maxQty, required this.discountPct});

  final int minQty;
  final int? maxQty;
  final num discountPct;

  @override
  List<Object?> get props => [minQty, maxQty, discountPct];
}

/// Référence d'origine ou équivalente qui a fait trouver la pièce (recherche par n° de pièce).
class MatchedReference extends Equatable {
  const MatchedReference({required this.brand, required this.reference, required this.kind});

  final String brand;
  final String reference;

  /// `oem` (d'origine), `equivalent` ou `aftermarket`.
  final String kind;

  /// « Réf. d'origine Toyota 04152-YZZA1 », « Équivalent Bosch 0 451 103 316 ».
  String get label => '${kind == 'oem' ? 'Réf. d\'origine' : 'Équivalent'} $brand $reference';

  @override
  List<Object?> get props => [brand, reference, kind];
}

/// Pièces en pré-commande au-delà du stock (même limite que le serveur).
const preorderMax = 20;

/// Pièce telle qu'elle apparaît dans une liste.
class Product extends Equatable {
  const Product({
    required this.id,
    required this.reference,
    required this.designation,
    this.manufacturer,
    this.category,
    this.brands = const [],
    this.isUniversal = false,
    this.thumbnailUrl,
    this.price,
    this.priceTtc,
    this.stockQuantity = 0,
    this.deliveryDays,
    this.orderable = false,
    this.ratingAvg,
    this.ratingCount = 0,
    this.condition = PartCondition.newPart,
    this.conditionGrade,
    this.warrantyDays,
    this.proPriceFromTtc,
    this.priceTiers = const [],
    this.proDiscounts = const [],
    this.proMaxDiscountPct,
    this.viewerIsPro = false,
    this.matchedReference,
  });

  final String id;
  final String reference;
  final String designation;
  final String? manufacturer;
  final String? category;
  final List<String> brands;
  final bool isUniversal;
  final String? thumbnailUrl;
  final num? price;
  final num? priceTtc;
  final int stockQuantity;
  final int? deliveryDays;
  final bool orderable;
  final num? ratingAvg;
  final int ratingCount;
  final PartCondition condition;
  final String? conditionGrade;
  final int? warrantyDays;
  final num? proPriceFromTtc;
  final List<PriceTier> priceTiers;
  final List<ProDiscount> proDiscounts;
  final num? proMaxDiscountPct;
  final bool viewerIsPro;

  /// Recherche par référence : celle qui correspond (sinon null).
  final MatchedReference? matchedReference;

  bool get inStock => stockQuantity > 0;

  /// Rupture de stock mais commandable : Kickas la commande au fournisseur pour le client.
  bool get preorder => orderable && !inStock;

  /// « En stock », « Pré-commande » (rupture) ou « Indisponible » (sans prix).
  String get stockLabel => inStock ? 'En stock' : (orderable ? 'Pré-commande' : 'Indisponible');

  @override
  List<Object?> get props => [id, reference, priceTtc, stockQuantity, orderable, viewerIsPro, matchedReference];
}
