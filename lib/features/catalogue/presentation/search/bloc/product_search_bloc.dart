import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/bloc/event_transformers.dart';
import '../../../../../core/bloc/load_status.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../domain/entities/product.dart';
import '../../../domain/entities/product_query.dart';
import '../../../domain/repositories/catalogue_repository.dart';

part 'product_search_event.dart';
part 'product_search_state.dart';

/// Recherche paginée avec défilement infini.
///
/// - saisie : anti-rebond + `restartable` (une frappe annule la requête précédente) ;
/// - page suivante : `droppable` (pas de double chargement en bout de liste).
class ProductSearchBloc extends Bloc<ProductSearchEvent, ProductSearchState> {
  ProductSearchBloc(this._repository, {ProductQuery initial = const ProductQuery(), this.pageSize = 20})
    : super(ProductSearchState(query: initial)) {
    on<SearchTextChanged>(_onText, transformer: debounceRestartable(const Duration(milliseconds: 350)));
    on<SearchQueryReplaced>(_onReplaced, transformer: restartable());
    on<SearchRefreshed>(_onRefreshed, transformer: restartable());
    on<SearchNextPageRequested>(_onNextPage, transformer: droppable());
  }

  final CatalogueRepository _repository;
  final int pageSize;

  Future<void> _onText(SearchTextChanged e, Emitter<ProductSearchState> emit) {
    final text = e.text.trim();
    if (text == (state.query.search ?? '')) return Future.value();
    return _load(state.query.copyWith(search: () => text.isEmpty ? null : text), emit);
  }

  Future<void> _onReplaced(SearchQueryReplaced e, Emitter<ProductSearchState> emit) => _load(e.query, emit);

  Future<void> _onRefreshed(SearchRefreshed e, Emitter<ProductSearchState> emit) => _load(state.query, emit);

  Future<void> _load(ProductQuery query, Emitter<ProductSearchState> emit) async {
    emit(state.copyWith(query: query, status: LoadStatus.loading));
    try {
      final page = await _repository.products(query, limit: pageSize);
      emit(
        state.copyWith(
          status: LoadStatus.success,
          items: page.items,
          total: page.total,
          page: page.page,
          hasMore: page.hasMore,
        ),
      );
    } on AppException catch (err) {
      emit(state.copyWith(status: LoadStatus.failure, error: err.message));
    }
  }

  Future<void> _onNextPage(SearchNextPageRequested e, Emitter<ProductSearchState> emit) async {
    if (!state.hasMore || !state.status.isSuccess) return;
    emit(state.copyWith(loadingMore: true));
    try {
      final page = await _repository.products(state.query, page: state.page + 1, limit: pageSize);
      emit(
        state.copyWith(
          items: [...state.items, ...page.items],
          page: page.page,
          hasMore: page.hasMore,
          loadingMore: false,
        ),
      );
    } on AppException catch (err) {
      emit(state.copyWith(loadingMore: false, error: err.message));
    }
  }
}
