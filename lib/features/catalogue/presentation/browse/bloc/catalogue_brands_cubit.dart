import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/bloc/load_status.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../account/domain/entities/profile.dart';
import '../../../../account/domain/repositories/account_repository.dart';
import '../../../domain/entities/catalogue_facets.dart';
import '../../../domain/repositories/catalogue_repository.dart';

/// Raccourci vers le catalogue du véhicule du garage.
typedef GarageShortcut = ({Vehicle vehicle, FacetBrand brand, FacetModel model});

class CatalogueBrandsState extends Equatable {
  const CatalogueBrandsState({
    this.status = LoadStatus.initial,
    this.brands = const [],
    this.query = '',
    this.universalCount = 0,
    this.garage,
    this.error,
  });

  final LoadStatus status;

  /// Toutes les marques du référentiel, comme sur le site (A→Z, ordre de l'API).
  final List<FacetBrand> brands;
  final String query;
  final int universalCount;
  final GarageShortcut? garage;
  final String? error;

  List<FacetBrand> get visible {
    final q = query.trim().toLowerCase();
    return q.isEmpty ? brands : brands.where((b) => b.name.toLowerCase().contains(q)).toList();
  }

  CatalogueBrandsState copyWith({
    LoadStatus? status,
    List<FacetBrand>? brands,
    String? query,
    int? universalCount,
    GarageShortcut? Function()? garage,
    String? error,
  }) => CatalogueBrandsState(
    status: status ?? this.status,
    brands: brands ?? this.brands,
    query: query ?? this.query,
    universalCount: universalCount ?? this.universalCount,
    garage: garage != null ? garage() : this.garage,
    error: error,
  );

  @override
  List<Object?> get props => [status, brands, query, universalCount, garage, error];
}

/// Étape 1 du catalogue : choix de la marque.
class CatalogueBrandsCubit extends Cubit<CatalogueBrandsState> {
  CatalogueBrandsCubit(this._catalogue, this._account) : super(const CatalogueBrandsState());

  final CatalogueRepository _catalogue;
  final AccountRepository _account;

  Future<void> load({bool forceRefresh = false}) async {
    emit(state.copyWith(status: LoadStatus.loading));
    try {
      final facets = await _catalogue.facets(forceRefresh: forceRefresh);
      final brands = facets.brands;
      emit(
        state.copyWith(
          status: LoadStatus.success,
          brands: brands,
          universalCount: facets.universalCount,
          garage: () => null,
        ),
      );
      await _loadGarage(facets);
    } on AppException catch (e) {
      emit(state.copyWith(status: LoadStatus.failure, error: e.message));
    }
  }

  /// Le garage est un plus : une erreur ici ne bloque pas le choix de la marque.
  Future<void> _loadGarage(CatalogueFacets facets) async {
    try {
      final vehicles = await _account.vehicles();
      final v = vehicles.where((v) => v.isDefault).firstOrNull ?? vehicles.firstOrNull;
      final match = v?.vehicleModelId == null ? null : facets.modelById(v!.vehicleModelId!);
      if (isClosed || match == null) return;
      emit(state.copyWith(garage: () => (vehicle: v!, brand: match.$1, model: match.$2)));
    } on AppException {
      // ignoré
    }
  }

  void search(String query) => emit(state.copyWith(query: query));
}
