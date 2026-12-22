import 'package:equatable/equatable.dart';

import 'product.dart';

class ProductSpec extends Equatable {
  const ProductSpec(this.label, this.value);

  final String label;
  final String value;

  @override
  List<Object?> get props => [label, value];
}

class ProductFitment extends Equatable {
  const ProductFitment({
    required this.vehicleModelId,
    required this.modelName,
    this.brandName,
    this.yearFrom,
    this.yearTo,
    this.engine,
  });

  final String vehicleModelId;
  final String modelName;
  final String? brandName;
  final int? yearFrom;
  final int? yearTo;
  final String? engine;

  String get years => switch ((yearFrom, yearTo)) {
    (null, null) => 'Toutes années',
    (final int f, null) => 'depuis $f',
    (null, final int t) => "jusqu'à $t",
    (final int f, final int t) => f == t ? '$f' : '$f–$t',
  };

  @override
  List<Object?> get props => [vehicleModelId, yearFrom, yearTo, engine];
}

class ProductPhoto extends Equatable {
  const ProductPhoto({required this.id, required this.url, this.thumbnailUrl});

  final String id;
  final String url;
  final String? thumbnailUrl;

  @override
  List<Object?> get props => [id];
}

class ProductDetail extends Equatable {
  const ProductDetail({
    required this.product,
    this.description,
    this.conditionNotes,
    this.specs = const [],
    this.fitments = const [],
    this.photos = const [],
  });

  final Product product;
  final String? description;
  final String? conditionNotes;
  final List<ProductSpec> specs;
  final List<ProductFitment> fitments;
  final List<ProductPhoto> photos;

  @override
  List<Object?> get props => [product, description, specs, fitments, photos];
}
