import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/bloc/load_status.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/account/domain/entities/profile.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/catalogue_facets.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_query.dart';
import 'package:gocab_mobile/features/catalogue/presentation/home/bloc/home_cubit.dart';
import 'package:gocab_mobile/features/orders/domain/entities/order.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  late MockCatalogueRepository catalogue;
  late MockAccountRepository account;
  late MockOrdersRepository orders;

  Product p(String id) => Product(id: id, reference: id, designation: 'Pièce $id');
  Paged<Product> page(List<String> ids, {int page = 1, int pages = 2}) =>
      Paged(items: [for (final i in ids) p(i)], total: 40, page: page, pages: pages);

  setUpAll(() => registerFallbackValue(const ProductQuery()));
  setUp(() {
    catalogue = MockCatalogueRepository();
    account = MockAccountRepository();
    orders = MockOrdersRepository();
    when(
      () => catalogue.facets(forceRefresh: any(named: 'forceRefresh')),
    ).thenAnswer((_) async => const CatalogueFacets(categoryCards: [CategoryCard(name: 'Freinage', productCount: 6)]));
    when(() => catalogue.products(const ProductQuery(), limit: any(named: 'limit')))
        .thenAnswer((_) async => page(['a', 'b']));
    when(() => catalogue.products(const ProductQuery(), page: 2, limit: any(named: 'limit')))
        .thenAnswer((_) async => page(['b', 'c'], page: 2));
    when(
      () => catalogue.products(
        const ProductQuery(vehicleModelId: 'm1', year: 2021),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer((_) async => page(['v1'], pages: 1));
    when(() => account.vehicles()).thenAnswer(
      (_) async => const [
        Vehicle(id: 'car', vehicleModelId: 'm1', brandName: 'BESTUNE', modelName: 'T55', year: 2021, isDefault: true),
      ],
    );
    when(() => orders.list(limit: any(named: 'limit'))).thenAnswer(
      (_) async => const Paged(
        items: [
          Order(id: 'o1', orderNumber: 'CMD-1', status: OrderStatus.delivered),
          Order(id: 'o2', orderNumber: 'CMD-2', status: OrderStatus.shipped),
        ],
        total: 2,
        page: 1,
        pages: 1,
      ),
    );
  });

  blocTest<HomeCubit, HomeState>(
    'loads the feed, then the garage vehicle parts and the order in progress',
    build: () => HomeCubit(catalogue, account, orders),
    act: (c) => c.load(),
    verify: (c) {
      expect(c.state.status, LoadStatus.success);
      expect(c.state.facets.cards.single.name, 'Freinage');
      expect(c.state.feed.map((p) => p.id), ['a', 'b']);
      expect(c.state.forVehicle.single.id, 'v1');
      expect(c.state.activeOrder?.id, 'o2');
    },
  );

  blocTest<HomeCubit, HomeState>(
    'infinite feed appends the next page without duplicates',
    build: () => HomeCubit(catalogue, account, orders),
    act: (c) async {
      await c.load();
      await c.loadMore();
    },
    verify: (c) {
      expect(c.state.feed.map((p) => p.id), ['a', 'b', 'c']);
      expect(c.state.feedHasMore, isFalse);
    },
  );

  blocTest<HomeCubit, HomeState>(
    'personal sections failing never break the home page',
    setUp: () {
      when(() => account.vehicles()).thenThrow(AppException.unauthorized());
      when(() => orders.list(limit: any(named: 'limit'))).thenThrow(AppException.network());
    },
    build: () => HomeCubit(catalogue, account, orders),
    act: (c) => c.load(),
    verify: (c) {
      expect(c.state.status, LoadStatus.success);
      expect(c.state.vehicle, isNull);
      expect(c.state.activeOrder, isNull);
    },
  );
}
