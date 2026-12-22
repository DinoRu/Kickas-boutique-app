import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/bloc/load_status.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_query.dart';
import 'package:gocab_mobile/features/catalogue/presentation/search/bloc/product_search_bloc.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

Product _p(String id) => Product(id: id, reference: 'R-$id', designation: 'Pièce $id');

void main() {
  late MockCatalogueRepository repo;

  setUpAll(() => registerFallbackValue(const ProductQuery()));
  setUp(() => repo = MockCatalogueRepository());

  blocTest<ProductSearchBloc, ProductSearchState>(
    'debounces typing: only the last text is searched',
    setUp: () => when(
      () => repo.products(
        any(),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer((_) async => Paged(items: [_p('1')], total: 1, page: 1, pages: 1)),
    build: () => ProductSearchBloc(repo),
    act: (b) async {
      b
        ..add(const SearchTextChanged('fil'))
        ..add(const SearchTextChanged('filtre'));
      await Future<void>.delayed(const Duration(milliseconds: 450));
    },
    verify: (_) {
      verify(() => repo.products(const ProductQuery(search: 'filtre'), page: 1, limit: 20)).called(1);
      verifyNever(
        () => repo.products(
          const ProductQuery(search: 'fil'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      );
    },
  );

  blocTest<ProductSearchBloc, ProductSearchState>(
    'loads the next page and appends results',
    setUp: () {
      when(() => repo.products(any(), page: 1, limit: 2))
          .thenAnswer((_) async => Paged(items: [_p('1'), _p('2')], total: 3, page: 1, pages: 2));
      when(() => repo.products(any(), page: 2, limit: 2))
          .thenAnswer((_) async => Paged(items: [_p('3')], total: 3, page: 2, pages: 2));
    },
    build: () => ProductSearchBloc(repo, pageSize: 2),
    act: (b) async {
      b.add(const SearchQueryReplaced(ProductQuery(category: 'Freinage')));
      await Future<void>.delayed(Duration.zero);
      b.add(const SearchNextPageRequested());
    },
    skip: 2,
    expect: () => [
      isA<ProductSearchState>().having((s) => s.loadingMore, 'loadingMore', true),
      isA<ProductSearchState>()
          .having((s) => s.items.map((p) => p.id), 'ids', ['1', '2', '3'])
          .having((s) => s.hasMore, 'hasMore', false)
          .having((s) => s.status, 'status', LoadStatus.success),
    ],
  );
}
