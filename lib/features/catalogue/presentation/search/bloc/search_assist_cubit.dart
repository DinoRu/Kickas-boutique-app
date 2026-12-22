import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../account/domain/entities/profile.dart';
import '../../../../account/domain/repositories/account_repository.dart';
import '../../../domain/entities/catalogue_facets.dart';
import '../../../domain/entities/product.dart';
import '../../../domain/entities/product_query.dart';
import '../../../domain/repositories/catalogue_repository.dart';
import '../../../domain/search/recent_searches.dart';
import '../../../domain/search/search_text.dart';

/// Écran de recherche avant les résultats : véhicule du garage, recherches récentes,
/// catégories, et suggestions pendant la saisie (catégories, véhicule reconnu, 5 pièces).
class SearchAssistState extends Equatable {
  const SearchAssistState({
    this.facets,
    this.vehicle,
    this.recents = const [],
    this.text = '',
    this.products = const [],
    this.productsLoading = false,
  });

  final CatalogueFacets? facets;
  final Vehicle? vehicle;
  final List<String> recents;

  /// Saisie en cours (les suggestions portent sur elle).
  final String text;
  final List<Product> products;
  final bool productsLoading;

  /// Catégories les plus fournies d'abord.
  List<CategoryCard> get categories {
    final f = facets;
    if (f == null) return const [];
    return f.categoryCards.isNotEmpty ? f.categoryCards : [for (final c in f.categories) CategoryCard(name: c)];
  }

  List<String> get matchedCategories => matchingCategories(text, categories.map((c) => c.name)).take(3).toList();

  VehicleInText? get matchedVehicle => facets == null ? null : findVehicleInText(text, facets!);

  /// Le véhicule du garage, s'il est dans le référentiel (sinon on ne peut pas filtrer dessus).
  ProductQuery? get vehicleQuery {
    final v = vehicle;
    if (v?.vehicleModelId == null) return null;
    return ProductQuery(brandId: v!.brandId, vehicleModelId: v.vehicleModelId, year: v.year);
  }

  SearchAssistState copyWith({
    CatalogueFacets? facets,
    Vehicle? Function()? vehicle,
    List<String>? recents,
    String? text,
    List<Product>? products,
    bool? productsLoading,
  }) => SearchAssistState(
    facets: facets ?? this.facets,
    vehicle: vehicle != null ? vehicle() : this.vehicle,
    recents: recents ?? this.recents,
    text: text ?? this.text,
    products: products ?? this.products,
    productsLoading: productsLoading ?? this.productsLoading,
  );

  @override
  List<Object?> get props => [facets, vehicle, recents, text, products, productsLoading];
}

class SearchAssistCubit extends Cubit<SearchAssistState> {
  SearchAssistCubit(this._catalogue, this._account, this._recents, {this.debounce = const Duration(milliseconds: 300)})
    : super(const SearchAssistState());

  final CatalogueRepository _catalogue;
  final AccountRepository _account;
  final RecentSearches _recents;
  final Duration debounce;
  Timer? _timer;
  int _request = 0;

  /// Chaque source est indépendante : une erreur sur l'une n'empêche pas les autres.
  Future<void> load() async {
    await Future.wait([
      _catalogue.facets().then((f) => _emit(state.copyWith(facets: f)), onError: (_) {}),
      _account.vehicles().then((list) {
        final v = list.where((v) => v.isDefault).firstOrNull ?? list.firstOrNull;
        _emit(state.copyWith(vehicle: () => v));
      }, onError: (_) {}),
      _recents.read().then((r) => _emit(state.copyWith(recents: r)), onError: (_) {}),
    ]);
  }

  /// Saisie : suggestions locales tout de suite, pièces du serveur après une courte pause.
  void type(String text) {
    _timer?.cancel();
    final t = text.trim();
    _emit(state.copyWith(text: t, products: t.length < 2 ? const [] : null, productsLoading: t.length >= 2));
    if (t.length < 2) return;
    _timer = Timer(debounce, () => _suggest(t));
  }

  Future<void> _suggest(String t) async {
    final id = ++_request;
    try {
      final page = await _catalogue.products(ProductQuery(search: t), limit: 5);
      if (id == _request && state.text == t) _emit(state.copyWith(products: page.items, productsLoading: false));
    } catch (_) {
      if (id == _request) _emit(state.copyWith(products: const [], productsLoading: false));
    }
  }

  Future<void> remember(String text) async {
    try {
      _emit(state.copyWith(recents: await _recents.add(text)));
    } catch (_) {}
  }

  Future<void> forget(String text) async {
    try {
      _emit(state.copyWith(recents: await _recents.remove(text)));
    } catch (_) {}
  }

  Future<void> clearRecents() async {
    try {
      await _recents.clear();
      _emit(state.copyWith(recents: const []));
    } catch (_) {}
  }

  void _emit(SearchAssistState s) {
    if (!isClosed) emit(s);
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
