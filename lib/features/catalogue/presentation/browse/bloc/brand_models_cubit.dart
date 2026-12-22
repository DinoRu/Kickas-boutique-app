import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/bloc/load_status.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../domain/entities/catalogue_facets.dart';
import '../../../domain/repositories/catalogue_repository.dart';

class BrandModelsState extends Equatable {
  const BrandModelsState({this.status = LoadStatus.initial, this.brand, this.error});

  final LoadStatus status;
  final FacetBrand? brand;
  final String? error;

  /// Tous les modèles de la marque, comme sur le site ; ceux sans pièce sont « Bientôt disponibles ».
  List<FacetModel> get models => brand?.models ?? const [];

  @override
  List<Object?> get props => [status, brand, error];
}

/// Étape 2 du catalogue : modèles de la marque qui ont des pièces.
class BrandModelsCubit extends Cubit<BrandModelsState> {
  BrandModelsCubit(this._catalogue, this.brandId) : super(const BrandModelsState());

  final CatalogueRepository _catalogue;
  final String brandId;

  Future<void> load({bool forceRefresh = false}) async {
    emit(BrandModelsState(status: LoadStatus.loading, brand: state.brand));
    try {
      final brand = (await _catalogue.facets(forceRefresh: forceRefresh)).brand(brandId);
      emit(
        brand == null
            ? const BrandModelsState(status: LoadStatus.failure, error: "Cette marque n'est plus au catalogue.")
            : BrandModelsState(status: LoadStatus.success, brand: brand),
      );
    } on AppException catch (e) {
      emit(BrandModelsState(status: LoadStatus.failure, brand: state.brand, error: e.message));
    }
  }
}
