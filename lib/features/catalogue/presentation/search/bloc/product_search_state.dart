part of 'product_search_bloc.dart';

final class ProductSearchState extends Equatable {
  const ProductSearchState({
    this.query = const ProductQuery(),
    this.status = LoadStatus.initial,
    this.items = const [],
    this.total = 0,
    this.page = 0,
    this.hasMore = true,
    this.loadingMore = false,
    this.error,
  });

  final ProductQuery query;
  final LoadStatus status;
  final List<Product> items;
  final int total;
  final int page;
  final bool hasMore;
  final bool loadingMore;
  final String? error;

  ProductSearchState copyWith({
    ProductQuery? query,
    LoadStatus? status,
    List<Product>? items,
    int? total,
    int? page,
    bool? hasMore,
    bool? loadingMore,
    String? error,
  }) => ProductSearchState(
    query: query ?? this.query,
    status: status ?? this.status,
    items: items ?? this.items,
    total: total ?? this.total,
    page: page ?? this.page,
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error,
  );

  @override
  List<Object?> get props => [query, status, items, total, page, hasMore, loadingMore, error];
}
