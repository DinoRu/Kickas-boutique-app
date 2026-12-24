import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/account/domain/entities/profile.dart';
import 'package:gocab_mobile/features/account/domain/repositories/account_repository.dart';
import 'package:gocab_mobile/features/cart/domain/entities/cart.dart';
import 'package:gocab_mobile/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_detail.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_query.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_reviews.dart';
import 'package:gocab_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';
import 'package:gocab_mobile/features/catalogue/presentation/product/pages/product_page.dart';
import 'package:gocab_mobile/features/catalogue/presentation/product/widgets/product_header.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  const product = Product(
    id: 'p1',
    reference: 'AMV-001',
    designation: 'Amortisseur avant droit Toyota Corolla',
    category: 'Suspension',
    priceTtc: 17700,
    price: 15000,
    stockQuantity: 3,
    deliveryDays: 2,
    warrantyDays: 180,
    orderable: true,
  );
  const detail = ProductDetail(
    product: product,
    description: 'Amortisseur à gaz, monté en première monte.',
    specs: [ProductSpec('Position', 'Avant droit')],
    fitments: [
      ProductFitment(
        vehicleModelId: 'corolla',
        modelName: 'Corolla',
        brandName: 'Toyota',
        yearFrom: 2014,
        yearTo: 2019,
      ),
    ],
  );

  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    registerFallbackValue(const ProductQuery());
  });

  setUp(() async {
    final catalogue = MockCatalogueRepository();
    final account = MockAccountRepository();
    when(() => catalogue.product('p1')).thenAnswer((_) async => detail);
    when(() => catalogue.reviews('p1', limit: any(named: 'limit'))).thenAnswer(
      (_) async => const ProductReviews(
        average: 4.5,
        count: 2,
        distribution: {5: 1, 4: 1},
        items: [ProductReview(id: 'r1', rating: 5, author: 'Awa K.', comment: 'Parfait', verified: true)],
      ),
    );
    when(() => catalogue.products(any(), limit: any(named: 'limit'))).thenAnswer(
      (_) async => const Paged<Product>(
        items: [
          product,
          Product(id: 'p2', reference: 'CPL-1', designation: 'Coupelle amortisseur', category: 'Suspension'),
          Product(id: 'p3', reference: 'BRL-2', designation: 'Biellette de barre', category: 'Suspension'),
        ],
        total: 3,
        page: 1,
        pages: 1,
      ),
    );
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
    await sl.reset();
    sl
      ..registerSingleton<CatalogueRepository>(catalogue)
      ..registerSingleton<AccountRepository>(account);
  });

  Future<void> pump(WidgetTester tester) async {
    final cartRepo = MockCartRepository();
    when(cartRepo.fetch).thenAnswer((_) async => const Cart());
    await tester.pumpWidget(
      withWatch(
        BlocProvider(
          create: (_) => CartBloc(cartRepo),
          child: const MaterialApp(
            home: ProductPage(productId: 'p1', preview: product),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the title on the photo, the sections and both purchase buttons', (tester) async {
    await pump(tester);

    expect(find.text('Amortisseur avant droit Toyota Corolla'), findsWidgets);
    expect(find.text('Ajouter au panier'), findsOneWidget);
    expect(find.text('Acheter maintenant'), findsOneWidget);
    expect(find.text('Compatible avec votre véhicule', skipOffstage: false), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Livraison et retrait'),
      find.byType(CustomScrollView),
      const Offset(0, -200),
    );
    expect(find.textContaining('Plus que 3 disponibles'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolling collapses the photo into the app bar without layout errors', (tester) async {
    await pump(tester);
    final photo = find.byType(PageView).first;
    final expanded = tester.getRect(photo).height;
    expect(expanded, greaterThan(300), reason: 'photo occupies the top of the screen');

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(photo).height,
      lessThanOrEqualTo(kToolbarHeight + productTabsHeight + 1),
      reason: 'collapsed into the bar',
    );
    await tester.dragUntilVisible(find.text('Avis clients'), find.byType(CustomScrollView), const Offset(0, -300));
    expect(find.text('Achat vérifié'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('similar parts are a vertical grid at the end of the page', (tester) async {
    await pump(tester);
    await tester.dragUntilVisible(
      find.text('Biellette de barre'),
      find.byType(CustomScrollView),
      const Offset(0, -300),
    );
    expect(find.text('Recommandé pour vous'), findsOneWidget);
    expect(find.text('Coupelle amortisseur'), findsOneWidget);
    // Même ligne de la grille : défilement vertical, pas de carrousel horizontal.
    expect(
      tester.getTopLeft(find.text('Coupelle amortisseur')).dy,
      tester.getTopLeft(find.text('Biellette de barre')).dy,
    );
    expect(find.byWidgetPredicate((w) => w is ListView && w.scrollDirection == Axis.horizontal), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('price comes before the name; quick details open the full list', (tester) async {
    await pump(tester);
    final price = tester.getTopLeft(find.text('17 700 FCFA').first).dy;
    final name = tester.getTopLeft(find.text('Amortisseur avant droit Toyota Corolla').first).dy;
    expect(price, lessThan(name));

    await tester.dragUntilVisible(find.text('Détails rapides'), find.byType(CustomScrollView), const Offset(0, -200));
    expect(find.text('AMV-001'), findsOneWidget);
    expect(find.text('Avant droit'), findsOneWidget);
    await tester.tap(find.text('Détails rapides'));
    await tester.pumpAndSettle();
    expect(find.text('Détails rapides'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(find.text('Détails rapides'), findsOneWidget);
  });

  testWidgets('once collapsed, the bar shows a search field and tabs that scroll to their section', (tester) async {
    await pump(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Rechercher une pièce'), findsOneWidget);

    await tester.tap(find.text('Avis'));
    await tester.pumpAndSettle();
    final reviews = tester.getTopLeft(find.text('Avis clients')).dy;
    final bar = kToolbarHeight + productTabsHeight;
    expect(reviews, greaterThan(bar), reason: 'not hidden under the bar');
    expect(reviews, lessThan(bar + 60), reason: 'section right under the tabs');
    expect(tester.takeException(), isNull);
  });
}
