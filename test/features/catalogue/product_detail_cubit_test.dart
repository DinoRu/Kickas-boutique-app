import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/bloc/load_status.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/account/domain/entities/profile.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/compatibility.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_detail.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_query.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_reviews.dart';
import 'package:gocab_mobile/features/catalogue/presentation/product/bloc/product_detail_cubit.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  late MockCatalogueRepository catalogue;
  late MockAccountRepository account;

  const product = Product(
    id: 'p1',
    reference: 'R1',
    designation: 'Amortisseur',
    category: 'Suspension',
    priceTtc: 17700,
    stockQuantity: 5,
  );
  const detail = ProductDetail(
    product: product,
    fitments: [ProductFitment(vehicleModelId: 'corolla', modelName: 'Corolla', yearFrom: 2014, yearTo: 2019)],
  );
  const other = Product(id: 'p2', reference: 'R2', designation: 'Coupelle', category: 'Suspension');
  const reviews = ProductReviews(average: 4.5, count: 2, distribution: {5: 1, 4: 1});

  setUpAll(() => registerFallbackValue(const ProductQuery()));

  setUp(() {
    catalogue = MockCatalogueRepository();
    account = MockAccountRepository();
    when(() => catalogue.reviews('p1', limit: any(named: 'limit'))).thenAnswer((_) async => reviews);
    when(() => catalogue.products(any(), limit: any(named: 'limit')))
        .thenAnswer((_) async => const Paged(items: [product, other], total: 2, page: 1, pages: 1));
    when(() => account.vehicles()).thenAnswer(
      (_) async => const [
        Vehicle(
          id: 'v1',
          vehicleModelId: 'corolla',
          brandName: 'Toyota',
          modelName: 'Corolla',
          year: 2018,
          isDefault: true,
        ),
      ],
    );
  });

  blocTest<ProductDetailCubit, ProductDetailState>(
    'loads the product, then reviews, similar parts (without itself) and compatibility',
    setUp: () => when(() => catalogue.product('p1')).thenAnswer((_) async => detail),
    build: () => ProductDetailCubit(catalogue, account, 'p1'),
    act: (c) => c.load(),
    verify: (c) {
      final s = c.state;
      expect(s.status, LoadStatus.success);
      expect(s.reviews, reviews);
      expect(s.similar.map((p) => p.id), ['p2']);
      expect(s.compatibility?.status, CompatibilityStatus.compatible);
      expect(s.compatibility?.vehicleLabel, 'Toyota Corolla 2018');
    },
  );

  blocTest<ProductDetailCubit, ProductDetailState>(
    'a failing secondary section does not break the page',
    setUp: () {
      when(() => catalogue.product('p1')).thenAnswer((_) async => detail);
      when(() => catalogue.reviews('p1', limit: any(named: 'limit'))).thenThrow(AppException.network());
      when(() => account.vehicles()).thenThrow(AppException.unauthorized());
    },
    build: () => ProductDetailCubit(catalogue, account, 'p1'),
    act: (c) => c.load(),
    verify: (c) {
      expect(c.state.status, LoadStatus.success);
      expect(c.state.reviews, isNull);
      expect(c.state.compatibility, isNull);
      expect(c.state.similar, isNotEmpty);
    },
  );

  test('the list card is shown before the full product arrives', () {
    final c = ProductDetailCubit(catalogue, account, 'p1', preview: product);
    expect(c.state.product, product);
    expect(c.state.totalTtc, 17700);
  });

  blocTest<ProductDetailCubit, ProductDetailState>(
    'quantity is clamped to the stock plus the pre-order allowance',
    build: () => ProductDetailCubit(catalogue, account, 'p1', preview: product),
    act: (c) => c
      ..setQuantity(50)
      ..setQuantity(0),
    expect: () => [
      isA<ProductDetailState>()
          .having((s) => s.quantity, 'quantity', 5 + preorderMax)
          .having((s) => s.backorder, 'backorder', preorderMax),
      isA<ProductDetailState>().having((s) => s.quantity, 'quantity', 1).having((s) => s.backorder, 'backorder', 0),
    ],
  );
}
