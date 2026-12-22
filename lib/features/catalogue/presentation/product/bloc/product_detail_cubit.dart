import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/bloc/load_status.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../account/domain/entities/profile.dart';
import '../../../../account/domain/repositories/account_repository.dart';
import '../../../domain/entities/compatibility.dart';
import '../../../domain/entities/product.dart';
import '../../../domain/entities/product_detail.dart';
import '../../../domain/entities/product_query.dart';
import '../../../domain/entities/product_reviews.dart';
import '../../../domain/repositories/catalogue_repository.dart';

class ProductDetailState extends Equatable {
  const ProductDetailState({
    this.status = LoadStatus.initial,
    this.preview,
    this.detail,
    this.quantity = 1,
    this.reviews,
    this.similar = const [],
    this.compatibility,
    this.error,
  });

  final LoadStatus status;

  /// Carte de la liste (affichée tout de suite, avant la fiche complète).
  final Product? preview;
  final ProductDetail? detail;
  final int quantity;

  /// Sections secondaires : chargées après la fiche, sans bloquer l'écran.
  final ProductReviews? reviews;
  final List<Product> similar;

  /// Compatibilité avec le véhicule par défaut du client (null : pas de véhicule).
  final Compatibility? compatibility;
  final String? error;

  Product? get product => detail?.product ?? preview;

  /// Quantité maximale commandable : le stock, plus la pré-commande au fournisseur.
  int get maxQuantity => (product?.stockQuantity ?? 0).clamp(0, 1 << 30) + preorderMax;

  /// Pièces de la quantité choisie qui partiront en pré-commande.
  int get backorder {
    final stock = (product?.stockQuantity ?? 0).clamp(0, 1 << 30);
    return quantity > stock ? quantity - stock : 0;
  }

  /// Prix unitaire TTC pour la quantité choisie (palier pro si applicable).
  num? get unitPriceTtc {
    final p = product;
    if (p == null) return null;
    final tier = p.priceTiers.where((t) => quantity >= t.minQty).fold<num?>(null, (_, t) => t.priceTtc);
    return tier ?? p.priceTtc;
  }

  num? get totalTtc => unitPriceTtc == null ? null : unitPriceTtc! * quantity;

  ProductDetailState copyWith({
    LoadStatus? status,
    ProductDetail? detail,
    int? quantity,
    ProductReviews? reviews,
    List<Product>? similar,
    Compatibility? compatibility,
    String? error,
  }) => ProductDetailState(
    status: status ?? this.status,
    preview: preview,
    detail: detail ?? this.detail,
    quantity: quantity ?? this.quantity,
    reviews: reviews ?? this.reviews,
    similar: similar ?? this.similar,
    compatibility: compatibility ?? this.compatibility,
    error: error,
  );

  @override
  List<Object?> get props => [status, preview, detail, quantity, reviews, similar, compatibility, error];
}

/// Fiche produit : la fiche d'abord, puis avis, pièces similaires et compatibilité
/// avec le véhicule du client, chargés en parallèle. Une section secondaire en échec
/// est simplement masquée : elle ne doit jamais empêcher d'acheter.
class ProductDetailCubit extends Cubit<ProductDetailState> {
  ProductDetailCubit(this._catalogue, this._account, this.productId, {Product? preview})
    : super(ProductDetailState(preview: preview));

  final CatalogueRepository _catalogue;
  final AccountRepository _account;
  final String productId;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading));
    final ProductDetail detail;
    try {
      detail = await _catalogue.product(productId);
    } on AppException catch (e) {
      emit(state.copyWith(status: LoadStatus.failure, error: e.message));
      return;
    }
    if (isClosed) return;
    emit(state.copyWith(status: LoadStatus.success, detail: detail));
    await Future.wait([_loadReviews(), _loadSimilar(detail), _loadCompatibility(detail)]);
  }

  void setQuantity(int q) => emit(state.copyWith(quantity: q.clamp(1, state.maxQuantity)));

  Future<void> _loadReviews() async {
    try {
      final reviews = await _catalogue.reviews(productId, limit: 3);
      if (!isClosed) emit(state.copyWith(reviews: reviews));
    } on AppException {
      // Section masquée.
    }
  }

  Future<void> _loadSimilar(ProductDetail detail) async {
    final category = detail.product.category;
    if (category == null) return;
    try {
      final page = await _catalogue.products(ProductQuery(category: category), limit: 21);
      final similar = page.items.where((p) => p.id != productId).take(20).toList();
      if (!isClosed) emit(state.copyWith(similar: similar));
    } on AppException {
      // Section masquée.
    }
  }

  Future<void> _loadCompatibility(ProductDetail detail) async {
    try {
      final vehicles = await _account.vehicles();
      final Vehicle? v = vehicles.where((v) => v.isDefault).firstOrNull ?? vehicles.firstOrNull;
      if (v == null || isClosed) return;
      final label = [v.brandName, v.modelName, v.year?.toString()].whereType<String>().join(' ');
      emit(
        state.copyWith(
          compatibility: checkCompatibility(
            detail,
            GarageVehicleRef(vehicleModelId: v.vehicleModelId, label: label, year: v.year),
          ),
        ),
      );
    } on AppException {
      // Pas de véhicule lisible : pas de bandeau.
    }
  }
}
