part of 'product_search_bloc.dart';

sealed class ProductSearchEvent extends Equatable {
  const ProductSearchEvent();

  @override
  List<Object?> get props => [];
}

/// Texte saisi dans la barre de recherche (anti-rebond 350 ms).
final class SearchTextChanged extends ProductSearchEvent {
  const SearchTextChanged(this.text);

  final String text;

  @override
  List<Object?> get props => [text];
}

/// Nouveaux filtres (catégorie, véhicule, état…) : recherche immédiate.
final class SearchQueryReplaced extends ProductSearchEvent {
  const SearchQueryReplaced(this.query);

  final ProductQuery query;

  @override
  List<Object?> get props => [query];
}

final class SearchNextPageRequested extends ProductSearchEvent {
  const SearchNextPageRequested();
}

final class SearchRefreshed extends ProductSearchEvent {
  const SearchRefreshed();
}
