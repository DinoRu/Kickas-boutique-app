import 'package:equatable/equatable.dart';

import 'product.dart';

/// Critères de recherche de pièces (paramètres de `GET /shop/products`).
class ProductQuery extends Equatable {
  const ProductQuery({
    this.search,
    this.category,
    this.brandId,
    this.vehicleModelId,
    this.year,
    this.condition,
    this.inStock,
    this.universal,
  });

  final String? search;
  final String? category;
  final String? brandId;
  final String? vehicleModelId;
  final int? year;
  final PartCondition? condition;
  final bool? inStock;

  /// Pièces universelles seulement (sans véhicule associé).
  final bool? universal;

  bool get isEmpty => this == const ProductQuery();

  int get filterCount =>
      [category, brandId, vehicleModelId, year, condition, inStock, universal].where((v) => v != null).length;

  ProductQuery copyWith({
    String? Function()? search,
    String? Function()? category,
    String? Function()? brandId,
    String? Function()? vehicleModelId,
    int? Function()? year,
    PartCondition? Function()? condition,
    bool? Function()? inStock,
    bool? Function()? universal,
  }) => ProductQuery(
    search: search != null ? search() : this.search,
    category: category != null ? category() : this.category,
    brandId: brandId != null ? brandId() : this.brandId,
    vehicleModelId: vehicleModelId != null ? vehicleModelId() : this.vehicleModelId,
    year: year != null ? year() : this.year,
    condition: condition != null ? condition() : this.condition,
    inStock: inStock != null ? inStock() : this.inStock,
    universal: universal != null ? universal() : this.universal,
  );

  Map<String, dynamic> toQueryParameters() => {
    'search': search?.trim(),
    'category': category,
    'brand_id': brandId,
    'vehicle_model_id': vehicleModelId,
    'year': year,
    'condition': condition?.apiValue,
    'in_stock': inStock,
    'universal': universal,
  };

  @override
  List<Object?> get props => [search, category, brandId, vehicleModelId, year, condition, inStock, universal];
}
