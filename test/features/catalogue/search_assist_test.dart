import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/account/domain/entities/profile.dart';
import 'package:gocab_mobile/features/account/domain/repositories/account_repository.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/catalogue_facets.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_query.dart';
import 'package:gocab_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';
import 'package:gocab_mobile/features/catalogue/domain/search/recent_searches.dart';
import 'package:gocab_mobile/features/catalogue/domain/search/search_text.dart';
import 'package:gocab_mobile/features/catalogue/presentation/search/pages/search_page.dart';
import 'package:gocab_mobile/shared/support/support_links.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

const _facets = CatalogueFacets(
  categoryCards: [
    CategoryCard(name: 'Freinage', productCount: 6),
    CategoryCard(name: 'Filtration', productCount: 5),
    CategoryCard(name: 'Éclairage', productCount: 2),
  ],
  brands: [
    FacetBrand(
      id: 'toyota',
      name: 'TOYOTA',
      productCount: 4,
      models: [
        FacetModel(id: 'corolla', name: 'Corolla'),
        FacetModel(id: 'hilux', name: 'Hilux'),
      ],
    ),
    FacetBrand(
      id: 'chery',
      name: 'CHERY',
      productCount: 9,
      models: [
        FacetModel(id: 't2', name: 'Tiggo 2'),
        FacetModel(id: 't2p', name: 'Tiggo 2 Pro'),
      ],
    ),
  ],
);

const _vehicle = Vehicle(
  id: 'v',
  vehicleModelId: 't2p',
  brandId: 'chery',
  brandName: 'CHERY',
  modelName: 'Tiggo 2 Pro',
  year: 2025,
  isDefault: true,
);

void main() {
  setUpAll(() => registerFallbackValue(const ProductQuery()));

  group('text understanding', () {
    test('accents, case and punctuation are ignored', () {
      expect(normalizeSearch('  Filtre à HUILE, avant! '), 'filtre a huile avant');
    });

    test('a vehicle typed with the part is recognised, longest model name wins', () {
      final v = findVehicleInText('Plaquettes tiggo 2 pro', _facets)!;
      expect((v.brand.id, v.model?.id, v.rest), ('chery', 't2p', 'Plaquettes'));
      final c = findVehicleInText('amortisseur corolla', _facets)!;
      expect((c.brand.id, c.model?.id, c.rest), ('toyota', 'corolla', 'amortisseur'));
      final b = findVehicleInText('batterie toyota', _facets)!;
      expect((b.brand.id, b.model, b.rest), ('toyota', null, 'batterie'));
      expect(findVehicleInText('bougie', _facets), isNull);
    });

    test('categories match despite plurals and accents', () {
      final cats = _facets.categoryCards.map((c) => c.name);
      expect(matchingCategories('frein', cats), ['Freinage']);
      expect(matchingCategories('eclairage', cats), ['Éclairage']);
      expect(matchingCategories('filtres', cats), ['Filtration']);
      expect(matchingCategories('x', cats), isEmpty);
    });

    test('the WhatsApp message names the part and the vehicle', () {
      final uri = supportWhatsApp(partRequestMessage(part: 'plaquette', vehicle: 'Chery Tiggo 2'));
      expect(uri.host, 'wa.me');
      expect(uri.queryParameters['text'], contains('je cherche : plaquette pour Chery Tiggo 2'));
    });
  });

  group('search screen', () {
    late MockCatalogueRepository catalogue;
    late MockAccountRepository account;
    late MockRecentSearches recents;
    final opened = <String>[];

    Future<void> pump(WidgetTester tester, {List<Vehicle> vehicles = const [_vehicle]}) async {
      catalogue = MockCatalogueRepository();
      account = MockAccountRepository();
      recents = MockRecentSearches();
      await sl.reset();
      sl
        ..registerSingleton<CatalogueRepository>(catalogue)
        ..registerSingleton<AccountRepository>(account)
        ..registerSingleton<RecentSearches>(recents);
      when(() => catalogue.facets(forceRefresh: any(named: 'forceRefresh'))).thenAnswer((_) async => _facets);
      when(
        () => catalogue.products(
          any(),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => const Paged(
          items: [
            Product(id: 'p1', reference: 'PLQ-1', designation: 'Plaquettes avant', priceTtc: 15000, orderable: true),
          ],
          total: 1,
          page: 1,
          pages: 1,
        ),
      );
      when(() => account.vehicles()).thenAnswer((_) async => vehicles);
      when(() => recents.read()).thenAnswer((_) async => ['filtre à huile']);
      when(() => recents.add(any())).thenAnswer((i) async => [i.positionalArguments.first as String, 'filtre à huile']);
      opened.clear();
      final router = GoRouter(
        initialLocation: '/r',
        routes: [
          GoRoute(path: '/r', builder: (_, _) => const SearchPage()),
          GoRoute(
            path: '/boutique/produits/:id',
            builder: (_, s) {
              opened.add(s.uri.path);
              return const Text('fiche');
            },
          ),
        ],
      );
      await tester.pumpWidget(withWatch(MaterialApp.router(routerConfig: router)));
      await tester.pumpAndSettle();
    }

    testWidgets('opens on help, not on the whole catalogue', (tester) async {
      await pump(tester);
      verifyNever(
        () => catalogue.products(
          any(),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      );
      expect(find.text('Chery Tiggo 2 Pro'), findsOneWidget);
      expect(find.text('filtre à huile'), findsOneWidget);
      expect(find.text('Freinage'), findsOneWidget);
      expect(find.text('6'), findsOneWidget, reason: 'parts count of the category');
      await tester.scrollUntilVisible(find.text('Pièce introuvable ?'), 200, scrollable: find.byType(Scrollable).last);
      expect(tester.takeException(), isNull);
    });

    testWidgets('my vehicle shortcut lists compatible parts', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Chery Tiggo 2 Pro'));
      await tester.pumpAndSettle();
      verify(
        () => catalogue.products(
          const ProductQuery(brandId: 'chery', vehicleModelId: 't2p', year: 2025),
          page: 1,
          limit: 20,
        ),
      ).called(1);
      expect(find.text('Plaquettes avant'), findsOneWidget);
    });

    testWidgets('no vehicle yet: invites to add one', (tester) async {
      await pump(tester, vehicles: const []);
      expect(find.text('Ajouter mon véhicule'), findsOneWidget);
    });

    testWidgets('typing suggests, and results come only on validation', (tester) async {
      await pump(tester);
      await tester.enterText(find.byType(TextField), 'plaquette tiggo 2');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.textContaining('Rechercher'), findsWidgets);
      expect(find.text('« plaquette » pour Chery Tiggo 2', findRichText: true), findsOneWidget);
      expect(find.text('Plaquettes avant'), findsOneWidget, reason: 'top parts from the server');
      verify(() => catalogue.products(const ProductQuery(search: 'plaquette tiggo 2'), limit: 5)).called(1);

      await tester.tap(find.text('« plaquette » pour Chery Tiggo 2', findRichText: true));
      await tester.pumpAndSettle();
      verify(
        () => catalogue.products(
          const ProductQuery(search: 'plaquette', brandId: 'chery', vehicleModelId: 't2'),
          page: 1,
          limit: 20,
        ),
      ).called(1);
      verify(() => recents.add('plaquette')).called(1);
      expect(find.text('Chery Tiggo 2'), findsOneWidget, reason: 'vehicle chip on the results');
    });

    testWidgets('a suggested part opens its page', (tester) async {
      await pump(tester);
      await tester.enterText(find.byType(TextField), 'plaq');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Plaquettes avant'));
      await tester.pumpAndSettle();
      expect(opened, ['/boutique/produits/p1']);
    });

    testWidgets('nothing found: offers WhatsApp with the search', (tester) async {
      await pump(tester);
      when(
        () => catalogue.products(
          any(),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer((_) async => const Paged<Product>(items: [], total: 0, page: 1, pages: 0));
      await tester.enterText(find.byType(TextField), 'cardan');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('Aucune pièce trouvée en ligne'), findsOneWidget);
      expect(find.text('Nous la cherchons pour vous'), findsOneWidget);
    });

    testWidgets('results are a compact list with price and stock; one tap switches to a grid', (tester) async {
      await pump(tester);
      await tester.enterText(find.byType(TextField), 'plaquette');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('1 résultat'), findsOneWidget);
      expect(find.text('Plaquettes avant'), findsOneWidget);
      expect(find.text('Pré-commande'), findsOneWidget, reason: 'out of stock parts can be pre-ordered');
      expect(find.byType(GridView), findsNothing);

      await tester.tap(find.byTooltip('Afficher en grille'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Afficher en liste'), findsOneWidget);
      expect(find.text('Plaquettes avant'), findsOneWidget);

      // Filtre rapide : un toucher l'active, un autre le retire.
      await tester.tap(find.text('En stock'));
      await tester.pumpAndSettle();
      expect(find.text('Filtres (1)'), findsOneWidget);
      await tester.tap(find.text('En stock'));
      await tester.pumpAndSettle();
      expect(find.text('Filtres'), findsOneWidget);
    });

    testWidgets('no layout overflow on a small phone with large text', (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester);
      expect(tester.takeException(), isNull, reason: 'start screen');
      await tester.enterText(find.byType(TextField), 'plaquette tiggo 2');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'suggestions');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'results list');
      await tester.tap(find.byTooltip('Afficher en grille'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'results grid');
    });
  });
}
