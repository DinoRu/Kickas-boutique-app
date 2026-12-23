import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gocab_mobile/app/router/routes.dart';
import 'package:gocab_mobile/core/bloc/load_status.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/account/domain/entities/profile.dart';
import 'package:gocab_mobile/features/account/domain/repositories/account_repository.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/catalogue_facets.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_query.dart';
import 'package:gocab_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';
import 'package:gocab_mobile/features/catalogue/presentation/browse/bloc/brand_models_cubit.dart';
import 'package:gocab_mobile/features/catalogue/presentation/browse/bloc/catalogue_brands_cubit.dart';
import 'package:gocab_mobile/features/catalogue/presentation/browse/bloc/model_catalogue_cubit.dart';
import 'package:gocab_mobile/features/catalogue/presentation/browse/pages/brand_models_page.dart';
import 'package:gocab_mobile/features/catalogue/presentation/browse/pages/catalogue_page.dart';
import 'package:gocab_mobile/features/catalogue/presentation/browse/pages/model_catalogue_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

const _facets = CatalogueFacets(
  universalCount: 6,
  brands: [
    FacetBrand(
      id: 'toy',
      name: 'TOYOTA',
      productCount: 7,
      models: [
        FacetModel(id: 'yaris', name: 'Yaris', productCount: 4),
        FacetModel(id: 'corolla', name: 'Corolla', productCount: 5, photoCredit: 'Photo : X / CC BY-SA 4.0'),
        FacetModel(id: 'rav4', name: 'RAV4'), // aucune pièce : « Bientôt disponible »
      ],
    ),
    FacetBrand(id: 'empty', name: 'LIFAN'), // aucune pièce : estompée
    FacetBrand(
      id: 'byd',
      name: 'BYD',
      productCount: 2,
      models: [FacetModel(id: 'f3', name: 'F3', productCount: 2)],
    ),
  ],
);

void main() {
  late MockCatalogueRepository catalogue;
  late MockAccountRepository account;

  setUpAll(() => registerFallbackValue(const ProductQuery()));

  setUp(() {
    catalogue = MockCatalogueRepository();
    account = MockAccountRepository();
    when(() => catalogue.facets(forceRefresh: any(named: 'forceRefresh'))).thenAnswer((_) async => _facets);
    when(() => account.vehicles()).thenAnswer((_) async => const <Vehicle>[]);
  });

  group('CatalogueBrandsCubit', () {
    blocTest<CatalogueBrandsCubit, CatalogueBrandsState>(
      'lists every brand, as the API (and the website) does, and filters by name',
      build: () => CatalogueBrandsCubit(catalogue, account),
      act: (c) async {
        await c.load();
        expect(c.state.brands.map((b) => b.name), ['TOYOTA', 'LIFAN', 'BYD']);
        expect(c.state.universalCount, 6);
        c.search(' toy');
      },
      verify: (c) => expect(c.state.visible.map((b) => b.id), ['toy']),
    );

    blocTest<CatalogueBrandsCubit, CatalogueBrandsState>(
      'offers the garage vehicle as a shortcut',
      setUp: () => when(() => account.vehicles()).thenAnswer(
        (_) async => const [
          Vehicle(id: 'v', vehicleModelId: 'corolla', brandName: 'Toyota', modelName: 'Corolla', isDefault: true),
        ],
      ),
      build: () => CatalogueBrandsCubit(catalogue, account),
      act: (c) => c.load(),
      verify: (c) {
        expect(c.state.garage?.brand.id, 'toy');
        expect(c.state.garage?.model.id, 'corolla');
      },
    );

    blocTest<CatalogueBrandsCubit, CatalogueBrandsState>(
      'a garage error does not block the brand list',
      setUp: () => when(() => account.vehicles()).thenThrow(const AppException.network()),
      build: () => CatalogueBrandsCubit(catalogue, account),
      act: (c) => c.load(),
      verify: (c) {
        expect(c.state.status, LoadStatus.success);
        expect(c.state.garage, isNull);
      },
    );

    blocTest<CatalogueBrandsCubit, CatalogueBrandsState>(
      'reports a load failure',
      setUp: () =>
          when(() => catalogue.facets(forceRefresh: any(named: 'forceRefresh')))
              .thenThrow(const AppException.network()),
      build: () => CatalogueBrandsCubit(catalogue, account),
      act: (c) => c.load(),
      verify: (c) => expect(c.state.status, LoadStatus.failure),
    );
  });

  group('BrandModelsCubit', () {
    blocTest<BrandModelsCubit, BrandModelsState>(
      'lists every model of the brand, as the website does',
      build: () => BrandModelsCubit(catalogue, 'toy'),
      act: (c) => c.load(),
      verify: (c) => expect(c.state.models.map((m) => m.name), ['Yaris', 'Corolla', 'RAV4']),
    );

    blocTest<BrandModelsCubit, BrandModelsState>(
      'an unknown brand is an error',
      build: () => BrandModelsCubit(catalogue, 'nope'),
      act: (c) => c.load(),
      verify: (c) => expect(c.state.status, LoadStatus.failure),
    );
  });

  group('ModelCatalogueCubit', () {
    blocTest<ModelCatalogueCubit, ModelCatalogueState>(
      'loads the brand, the model and its categories',
      setUp: () =>
          when(() => catalogue.modelCategories('corolla'))
              .thenAnswer((_) async => const [CategoryCard(name: 'Freinage', productCount: 3)]),
      build: () => ModelCatalogueCubit(catalogue, brandId: 'toy', modelId: 'corolla'),
      act: (c) => c.load(),
      verify: (c) {
        expect(c.state.brand?.name, 'TOYOTA');
        expect(c.state.model?.name, 'Corolla');
        expect(c.state.categories.single.name, 'Freinage');
      },
    );

    blocTest<ModelCatalogueCubit, ModelCatalogueState>(
      'reports a failure',
      setUp: () => when(() => catalogue.modelCategories(any())).thenThrow(const AppException.network()),
      build: () => ModelCatalogueCubit(catalogue, brandId: 'toy', modelId: 'corolla'),
      act: (c) => c.load(),
      verify: (c) => expect(c.state.status, LoadStatus.failure),
    );
  });

  testWidgets('brand → model → parts, filtered by category', (tester) async {
    when(() => catalogue.modelCategories('corolla')).thenAnswer(
      (_) async => const [
        CategoryCard(name: 'Freinage', productCount: 3),
        CategoryCard(name: 'Filtration', productCount: 2),
      ],
    );
    when(
      () => catalogue.products(
        any(),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer((inv) async {
      final q = inv.positionalArguments.first as ProductQuery;
      final n = q.category == 'Freinage' ? 3 : 5;
      return Paged(
        items: [
          for (var i = 0; i < n; i++) Product(id: 'p$i', reference: 'R$i', designation: 'Pièce $i', priceTtc: 1000),
        ],
        total: n,
        page: 1,
        pages: 1,
      );
    });
    await sl.reset();
    sl
      ..registerSingleton<CatalogueRepository>(catalogue)
      ..registerSingleton<AccountRepository>(account);

    final router = GoRouter(
      initialLocation: Routes.catalogue,
      routes: [
        GoRoute(
          path: Routes.catalogue,
          builder: (_, _) => const CataloguePage(),
          routes: [
            GoRoute(
              path: ':brandId',
              builder: (_, s) => BrandModelsPage(brandId: s.pathParameters['brandId']!),
              routes: [
                GoRoute(
                  path: ':modelId',
                  builder: (_, s) =>
                      ModelCataloguePage(brandId: s.pathParameters['brandId']!, modelId: s.pathParameters['modelId']!),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(withWatch(MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();

    // Étape 1 : recherche, raccourci pièces universelles, liste des marques.
    expect(find.text('Marques'), findsOneWidget);
    expect(find.text('Rechercher une marque'), findsOneWidget);
    expect(find.text('Pièces universelles'), findsOneWidget);
    expect(find.bySemanticsLabel('Lifan, bientôt disponible'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Toyota'));
    await tester.pumpAndSettle();

    // Étape 2 : grille des modèles, tuile « Toutes les pièces », recherche d'un modèle.
    expect(find.text('Modèles'), findsOneWidget);
    expect(find.bySemanticsLabel('Toutes les pièces, 7 pièces'), findsOneWidget);
    expect(find.text('Corolla'), findsOneWidget);
    expect(find.text('RAV4'), findsOneWidget);
    expect(find.text('Bientôt disponible'), findsOneWidget);
    expect(find.text('Rechercher un modèle Toyota'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'cor');
    await tester.pump();
    expect(find.text('Modèles « cor »'), findsOneWidget);
    expect(find.text('Yaris'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    await tester.tap(find.text('Corolla'));
    await tester.pumpAndSettle();

    // Étape 3 : pièces du modèle, fil d'Ariane, crédit photo, catégories.
    expect(find.text('Toyota Corolla'), findsOneWidget);
    expect(find.text('5 pièces compatibles'), findsOneWidget);
    expect(find.text('Photo : X / CC BY-SA 4.0'), findsOneWidget);
    expect(find.text('5 pièces'), findsOneWidget);
    verify(
      () => catalogue.products(
        const ProductQuery(vehicleModelId: 'corolla'),
        limit: any(named: 'limit'),
      ),
    ).called(1);

    await tester.tap(find.bySemanticsLabel('Freinage, 3 pièces'));
    await tester.pumpAndSettle();
    expect(find.text('3 pièces · Freinage'), findsOneWidget);

    // Le fil d'Ariane ramène aux modèles de la marque.
    await tester.tap(find.text('Toyota'));
    await tester.pumpAndSettle();
    expect(find.text('Modèles'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the search field filters brands; « Rechercher » opens the parts search', (tester) async {
    await sl.reset();
    sl
      ..registerSingleton<CatalogueRepository>(catalogue)
      ..registerSingleton<AccountRepository>(account);
    final router = GoRouter(
      initialLocation: Routes.catalogue,
      routes: [
        GoRoute(path: Routes.catalogue, builder: (_, _) => const CataloguePage()),
        GoRoute(path: Routes.search, builder: (_, s) => Text('Recherche ${s.uri.queryParameters['q']}')),
      ],
    );
    await tester.pumpWidget(withWatch(MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Toyota'), findsOneWidget);
    expect(find.bySemanticsLabel('BYD'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'toy');
    await tester.pump();
    expect(find.text('Marques « toy »'), findsOneWidget);
    expect(find.bySemanticsLabel('Toyota'), findsOneWidget);
    expect(find.bySemanticsLabel('BYD'), findsNothing);

    // Pas une marque : on propose de chercher la pièce.
    await tester.enterText(find.byType(TextField), 'plaquettes');
    await tester.pump();
    expect(find.text('Aucune marque « plaquettes »'), findsOneWidget);

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Recherche plaquettes'), findsOneWidget);
  });

  testWidgets('no layout overflow on a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(375 * 3, 700 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    when(() => account.vehicles()).thenAnswer(
      (_) async => const [
        Vehicle(id: 'v', vehicleModelId: 'corolla', brandName: 'Toyota', modelName: 'Corolla', isDefault: true),
      ],
    );
    when(() => catalogue.modelCategories(any())).thenAnswer(
      (_) async => const [
        CategoryCard(name: 'Freinage', productCount: 3),
        CategoryCard(name: 'Carrosserie et éclairage', productCount: 2),
      ],
    );
    when(
      () => catalogue.products(
        any(),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => Paged(
        items: [
          for (var i = 0; i < 4; i++) Product(id: 'p$i', reference: 'R$i', designation: 'Pièce $i', priceTtc: 125000),
        ],
        total: 4,
        page: 1,
        pages: 1,
      ),
    );
    await sl.reset();
    sl
      ..registerSingleton<CatalogueRepository>(catalogue)
      ..registerSingleton<AccountRepository>(account);
    for (final page in const [
      CataloguePage(),
      BrandModelsPage(brandId: 'toy'),
      ModelCataloguePage(brandId: 'toy', modelId: 'corolla'),
    ]) {
      await tester.pumpWidget(
        withWatch(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: page,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '${page.runtimeType}');
    }
  });
}
