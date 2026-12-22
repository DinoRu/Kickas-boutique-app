import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/bloc/load_status.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../domain/entities/catalogue_facets.dart';
import '../../../domain/repositories/catalogue_repository.dart';

class ModelCatalogueState extends Equatable {
  const ModelCatalogueState({
    this.status = LoadStatus.initial,
    this.brand,
    this.model,
    this.categories = const [],
    this.error,
  });

  final LoadStatus status;
  final FacetBrand? brand;
  final FacetModel? model;

  /// Catégories des pièces de ce modèle, les plus fournies d'abord.
  final List<CategoryCard> categories;
  final String? error;

  @override
  List<Object?> get props => [status, brand, model, categories, error];
}

/// Étape 3 du catalogue : en-tête du modèle et ses catégories (les pièces : ProductSearchBloc).
class ModelCatalogueCubit extends Cubit<ModelCatalogueState> {
  ModelCatalogueCubit(this._catalogue, {required this.brandId, required this.modelId})
    : super(const ModelCatalogueState());

  final CatalogueRepository _catalogue;
  final String brandId;
  final String modelId;

  Future<void> load() async {
    emit(const ModelCatalogueState(status: LoadStatus.loading));
    try {
      // Les deux requêtes partent ensemble ; les filtres sont souvent déjà en cache.
      final (facets, categories) = await (
        Future(() => _catalogue.facets()),
        Future(() => _catalogue.modelCategories(modelId)),
      ).wait;
      final match = facets.modelById(modelId);
      emit(
        ModelCatalogueState(
          status: LoadStatus.success,
          brand: match?.$1 ?? facets.brand(brandId),
          model: match?.$2,
          categories: categories,
        ),
      );
    } on ParallelWaitError<(CatalogueFacets?, List<CategoryCard>?), (AsyncError?, AsyncError?)> catch (e) {
      final error = e.errors.$1?.error ?? e.errors.$2?.error;
      emit(
        ModelCatalogueState(
          status: LoadStatus.failure,
          error: error is AppException ? error.message : const AppException.network().message,
        ),
      );
    }
  }
}
