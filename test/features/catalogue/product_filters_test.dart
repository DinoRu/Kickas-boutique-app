import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/app/router/routes.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/catalogue_facets.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_query.dart';
import 'package:gocab_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';
import 'package:gocab_mobile/features/catalogue/presentation/search/widgets/product_filters_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

const _facets = CatalogueFacets(
  categoryCards: [
    CategoryCard(name: 'Freinage', productCount: 6),
    CategoryCard(name: 'Filtration', productCount: 5),
  ],
  brands: [
    FacetBrand(
      id: 'chery',
      name: 'CHERY',
      productCount: 9,
      models: [
        FacetModel(id: 't2', name: 'Tiggo 2', productCount: 9),
        FacetModel(id: 't7', name: 'Tiggo 7'),
      ],
    ),
    FacetBrand(id: 'toyota', name: 'TOYOTA', productCount: 3),
  ],
);

void main() {
  setUpAll(() => registerFallbackValue(const ProductQuery()));

  test('filters survive the trip through the URL', () {
    const q = ProductQuery(
      search: 'plaquette',
      category: 'Freinage',
      brandId: 'chery',
      vehicleModelId: 't2',
      year: 2022,
      condition: PartCondition.used,
      inStock: true,
    );
    final uri = Uri.parse(Routes.searchFor(q));
    expect(uri.path, Routes.search);
    expect(Routes.queryFrom(uri.queryParameters), q);
    expect(Routes.searchFor(const ProductQuery()), Routes.search);
  });

  group('filter sheet', () {
    late MockCatalogueRepository repo;
    ProductQuery? result;

    Future<void> open(WidgetTester tester, {ProductQuery initial = const ProductQuery()}) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await sl.reset();
      repo = MockCatalogueRepository();
      sl.registerSingleton<CatalogueRepository>(repo);
      when(() => repo.facets(forceRefresh: any(named: 'forceRefresh'))).thenAnswer((_) async => _facets);
      // Le nombre dépend des critères : 0 pour Toyota, sinon 12 moins un par filtre.
      when(
        () => repo.products(
          any(),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer((i) async {
        final q = i.positionalArguments.first as ProductQuery;
        return Paged<Product>(
          items: const [],
          total: q.brandId == 'toyota' ? 0 : 12 - q.filterCount,
          page: 1,
          pages: 1,
        );
      });
      result = null;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async => result = await showProductFilters(context, initial: initial),
                  child: const Text('ouvrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
    }

    testWidgets('choosing vehicle, category, condition and stock shows the matching count', (tester) async {
      await open(tester);
      expect(find.text('Voir 12 pièces'), findsOneWidget);
      expect(find.text("Choisissez d'abord la marque"), findsOneWidget);

      await tester.tap(find.text('Toutes les marques'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chery'));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      await tester.tap(find.text('Tous les modèles'));
      await tester.pumpAndSettle();
      expect(find.text('Bientôt disponible'), findsOneWidget, reason: 'Tiggo 7 has no parts yet');
      await tester.tap(find.text('Tiggo 2'));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      await tester.tap(find.widgetWithText(ChoiceChip, 'Freinage'));
      await tester.scrollUntilVisible(find.text('Occasion'), 200, scrollable: find.byType(Scrollable).last);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Occasion'));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      await tester.scrollUntilVisible(find.text('En stock uniquement'), 200, scrollable: find.byType(Scrollable).last);
      await tester.tap(find.text('En stock uniquement'));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.text('Voir 7 pièces'), findsOneWidget);

      await tester.tap(find.text('Voir 7 pièces'));
      await tester.pumpAndSettle();
      expect(
        result,
        const ProductQuery(
          category: 'Freinage',
          brandId: 'chery',
          vehicleModelId: 't2',
          condition: PartCondition.used,
          inStock: true,
        ),
      );
    });

    testWidgets('no match disables the button; « Tout effacer » keeps the typed text', (tester) async {
      await open(
        tester,
        initial: const ProductQuery(search: 'filtre', brandId: 'toyota', inStock: true),
      );
      final button = find.widgetWithText(FilledButton, 'Aucune pièce : élargissez les filtres');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);

      await tester.tap(find.text('Tout effacer'));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      await tester.tap(find.text('Voir 12 pièces'));
      await tester.pumpAndSettle();
      expect(result, const ProductQuery(search: 'filtre'));
    });
  });
}
