import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/bloc/load_status.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/utils/paged.dart';
import '../../../../account/domain/entities/profile.dart';
import '../../../../account/domain/repositories/account_repository.dart';
import '../../../../orders/domain/entities/order.dart';
import '../../../../orders/domain/repositories/orders_repository.dart';
import '../../../domain/entities/catalogue_facets.dart';
import '../../../domain/entities/product.dart';
import '../../../domain/entities/product_query.dart';
import '../../../domain/repositories/catalogue_repository.dart';

class HomeState extends Equatable {
  const HomeState({
    this.status = LoadStatus.initial,
    this.facets = const CatalogueFacets(),
    this.feed = const [],
    this.feedPage = 0,
    this.feedHasMore = false,
    this.loadingMore = false,
    this.vehicle,
    this.forVehicle = const [],
    this.activeOrder,
    this.error,
  });

  final LoadStatus status;
  final CatalogueFacets facets;

  /// « Disponibles tout de suite » : pièces en stock, chargées page par page.
  final List<Product> feed;
  final int feedPage;
  final bool feedHasMore;
  final bool loadingMore;

  /// Véhicule par défaut du garage et pièces compatibles.
  final Vehicle? vehicle;
  final List<Product> forVehicle;

  /// Dernière commande en cours (suivi en un coup d'œil).
  final Order? activeOrder;
  final String? error;

  HomeState copyWith({
    LoadStatus? status,
    CatalogueFacets? facets,
    List<Product>? feed,
    int? feedPage,
    bool? feedHasMore,
    bool? loadingMore,
    Vehicle? vehicle,
    List<Product>? forVehicle,
    Order? activeOrder,
    bool clearActiveOrder = false,
    String? error,
  }) => HomeState(
    status: status ?? this.status,
    facets: facets ?? this.facets,
    feed: feed ?? this.feed,
    feedPage: feedPage ?? this.feedPage,
    feedHasMore: feedHasMore ?? this.feedHasMore,
    loadingMore: loadingMore ?? this.loadingMore,
    vehicle: vehicle ?? this.vehicle,
    forVehicle: forVehicle ?? this.forVehicle,
    activeOrder: clearActiveOrder ? null : activeOrder ?? this.activeOrder,
    error: error,
  );

  @override
  List<Object?> get props => [
    status,
    facets,
    feed,
    feedPage,
    feedHasMore,
    loadingMore,
    vehicle,
    forVehicle,
    activeOrder,
    error,
  ];
}

/// Accueil : l'essentiel d'abord (catégories, marques, pièces), puis les
/// sections personnelles (véhicule, commande en cours) sans bloquer l'écran.
class HomeCubit extends Cubit<HomeState> {
  HomeCubit(this._catalogue, this._account, this._orders) : super(const HomeState());

  final CatalogueRepository _catalogue;
  final AccountRepository _account;
  final OrdersRepository _orders;

  static const feedPageSize = 20;
  // Toutes les pièces, ruptures comprises : elles se pré-commandent.
  static const _feed = ProductQuery();

  Future<void> load({bool refresh = false}) async {
    emit(state.copyWith(status: state.feed.isEmpty ? LoadStatus.loading : state.status));
    try {
      final results = await Future.wait<Object>([
        _catalogue.facets(forceRefresh: refresh),
        _catalogue.products(_feed, limit: feedPageSize),
      ]);
      if (isClosed) return;
      final page = results[1] as Paged<Product>;
      emit(
        state.copyWith(
          status: LoadStatus.success,
          facets: results[0] as CatalogueFacets,
          feed: page.items,
          feedPage: 1,
          feedHasMore: page.hasMore,
        ),
      );
    } on AppException catch (e) {
      emit(state.copyWith(status: LoadStatus.failure, error: e.message));
      return;
    }
    await Future.wait([_loadVehicle(), _loadActiveOrder()]);
  }

  Future<void> loadMore() async {
    if (!state.feedHasMore || state.loadingMore || !state.status.isSuccess) return;
    emit(state.copyWith(loadingMore: true));
    try {
      final page = await _catalogue.products(_feed, page: state.feedPage + 1, limit: feedPageSize);
      final seen = state.feed.map((p) => p.id).toSet();
      emit(
        state.copyWith(
          feed: [...state.feed, ...page.items.where((p) => !seen.contains(p.id))],
          feedPage: state.feedPage + 1,
          feedHasMore: page.hasMore,
          loadingMore: false,
        ),
      );
    } on AppException {
      emit(state.copyWith(loadingMore: false));
    }
  }

  Future<void> _loadVehicle() async {
    try {
      final vehicles = await _account.vehicles();
      final v = vehicles.where((v) => v.isDefault).firstOrNull ?? vehicles.firstOrNull;
      if (v == null || isClosed) return;
      var parts = const <Product>[];
      if (v.vehicleModelId != null) {
        final page = await _catalogue.products(ProductQuery(vehicleModelId: v.vehicleModelId, year: v.year), limit: 10);
        parts = page.items;
      }
      if (!isClosed) emit(state.copyWith(vehicle: v, forVehicle: parts));
    } on AppException {
      // Section masquée.
    }
  }

  Future<void> _loadActiveOrder() async {
    try {
      final page = await _orders.list(limit: 5);
      final active = page.items.where((o) => _inProgress.contains(o.status)).firstOrNull;
      if (!isClosed) emit(state.copyWith(activeOrder: active, clearActiveOrder: active == null));
    } on AppException {
      // Section masquée.
    }
  }

  static const _inProgress = {OrderStatus.pending, OrderStatus.confirmed, OrderStatus.shipped, OrderStatus.ready};
}
