import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/features/account/domain/entities/account_inputs.dart';
import 'package:gocab_mobile/features/account/domain/entities/profile.dart';
import 'package:gocab_mobile/features/account/domain/repositories/account_repository.dart';
import 'package:gocab_mobile/features/catalogue/data/models/catalogue_mappers.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/catalogue_facets.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/vin_lookup.dart';
import 'package:gocab_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';
import 'package:gocab_mobile/features/catalogue/presentation/vin/bloc/vin_cubit.dart';
import 'package:gocab_mobile/features/catalogue/presentation/vin/pages/vin_search_page.dart';
import 'package:gocab_mobile/shared/device/vin_photo_reader.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

const _vin = 'LGXCE4CB2P0123456';

const _byd = VinLookup(
  vin: _vin,
  valid: true,
  wmi: 'LGX',
  manufacturer: 'BYD Auto',
  country: 'Chine',
  years: [2023, 1993],
  brandId: 'b-byd',
  brandName: 'BYD',
  models: [
    FacetModel(id: 'm-atto', name: 'Atto 3', productCount: 12),
    FacetModel(id: 'm-dolphin', name: 'Dolphin', productCount: 4),
  ],
);

void main() {
  setUpAll(() => registerFallbackValue(const VehicleInput()));

  late MockCatalogueRepository catalogue;
  late MockAccountRepository account;
  late MockVinPhotoReader photos;

  setUp(() {
    catalogue = MockCatalogueRepository();
    account = MockAccountRepository();
    photos = MockVinPhotoReader();
    when(() => catalogue.lookupVin(any())).thenAnswer((_) async => _byd);
    when(() => account.vehicles()).thenAnswer((_) async => const []);
    when(() => account.addVehicle(any())).thenAnswer((_) async => const []);
    when(() => account.updateVehicle(any(), any())).thenAnswer((_) async => const []);
  });

  group('mapper', () {
    test('reads the server answer, models with the most parts first', () {
      final r = CatalogueMappers.vin({
        'vin': _vin,
        'valid': true,
        'wmi': 'LGX',
        'brand_name': 'BYD',
        'manufacturer': 'BYD Auto',
        'country': 'Chine',
        'years': [2023, 1993],
        'brand': {'id': 'b-byd', 'name': 'BYD', 'logo_url': null},
        'models': [
          {'id': 'm1', 'name': 'Dolphin', 'thumbnail_url': null, 'product_count': 4},
          {'id': 'm2', 'name': 'Atto 3', 'thumbnail_url': null, 'product_count': 12},
        ],
      });
      expect(r.brandFound, isTrue);
      expect(r.years, [2023, 1993]);
      expect(r.models.map((m) => m.name), ['Atto 3', 'Dolphin']);
    });

    test('a model recognised by the Kickas VIN table comes first, with why', () {
      final r = CatalogueMappers.vin({
        'vin': _vin,
        'valid': true,
        'brand': {'id': 'b-byd', 'name': 'BYD'},
        'years': [2023, 1993],
        'models': [
          {'id': 'm1', 'name': 'Dolphin', 'product_count': 4},
          {'id': 'm2', 'name': 'Atto 3', 'product_count': 12},
          {'id': 'm3', 'name': 'Seal', 'product_count': 0},
        ],
        'suggestion': {'model_id': 'm3', 'confidence': 'learned', 'vins': 3, 'year_min': 2022, 'year_max': 2024},
      });
      expect(r.suggestion?.vins, 3);
      expect(r.suggestedModel?.name, 'Seal');
      expect(r.models.map((m) => m.name), ['Seal', 'Atto 3', 'Dolphin']);
    });

    test('no suggestion when the code is not known yet', () {
      final r = CatalogueMappers.vin({'vin': _vin, 'valid': true, 'models': [], 'suggestion': null});
      expect(r.suggestion, isNull);
      expect(r.suggestedModel, isNull);
    });

    test('an unknown maker keeps the decoded data but no brand', () {
      final r = CatalogueMappers.vin({
        'vin': _vin,
        'valid': true,
        'wmi': 'ZZZ',
        'years': [2020],
        'models': [],
      });
      expect(r.brandFound, isFalse);
      expect(r.wmi, 'ZZZ');
    });
  });

  test('cleanVin keeps letters and digits, uppercase', () {
    expect(cleanVin(' lgx-ce4 cb2.p0123456 '), _vin);
  });

  group('VinCubit', () {
    blocTest<VinCubit, VinState>(
      'a short VIN is refused without calling the server',
      build: () => VinCubit(catalogue, account, photos),
      act: (c) => c
        ..setText('LGXCE4')
        ..lookup(),
      verify: (c) {
        expect(c.state.error, contains('il en manque 11'));
        verifyNever(() => catalogue.lookupVin(any()));
      },
    );

    blocTest<VinCubit, VinState>(
      'lookup selects the most recent year; choosing a model saves it as default and opens its parts',
      build: () => VinCubit(catalogue, account, photos),
      act: (c) async {
        c.setText(_vin);
        await c.lookup();
        expect(c.state.year, 2023);
        await c.choose(_byd.models.first);
      },
      verify: (c) {
        final input = verify(() => account.addVehicle(captureAny())).captured.single as VehicleInput;
        expect(input.vehicleModelId, 'm-atto');
        expect(input.year, 2023);
        expect(input.vin, _vin);
        expect(input.isDefault, isTrue);
        final m = c.state.match!;
        expect(m.label, 'BYD Atto 3 2023');
        expect(m.saved, isTrue);
        expect(m.query.vehicleModelId, 'm-atto');
        expect(m.query.brandId, 'b-byd');
        expect(m.query.year, 2023);
      },
    );

    blocTest<VinCubit, VinState>(
      'a vehicle already in the garage with this VIN is updated, not duplicated',
      setUp: () => when(() => account.vehicles()).thenAnswer(
        (_) async => const [Vehicle(id: 'v1', brandName: 'BYD', modelName: 'Dolphin', vin: _vin, plate: '1234 AB 01')],
      ),
      build: () => VinCubit(catalogue, account, photos),
      act: (c) async {
        c.setText(_vin);
        await c.lookup();
        c.setYear(1993);
        await c.choose(_byd.models.first);
      },
      verify: (c) {
        verifyNever(() => account.addVehicle(any()));
        final input = verify(() => account.updateVehicle('v1', captureAny())).captured.single as VehicleInput;
        expect(input.plate, '1234 AB 01');
        expect(input.year, 1993);
      },
    );

    blocTest<VinCubit, VinState>(
      'the parts still open if saving to the garage fails',
      setUp: () => when(() => account.vehicles()).thenThrow(const AppException('Hors ligne')),
      build: () => VinCubit(catalogue, account, photos),
      act: (c) async {
        c.setText(_vin);
        await c.lookup();
        await c.choose(_byd.models.last);
      },
      verify: (c) {
        expect(c.state.match!.saved, isFalse);
        expect(c.state.match!.query.vehicleModelId, 'm-dolphin');
      },
    );
  });

  group('page', () {
    late List<Uri> opened;

    Future<void> pump(WidgetTester tester, {Size size = const Size(390, 844), double text = 1}) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await sl.reset();
      sl
        ..registerSingleton<CatalogueRepository>(catalogue)
        ..registerSingleton<AccountRepository>(account)
        ..registerSingleton<VinPhotoReader>(photos);
      opened = [];
      final router = GoRouter(
        initialLocation: '/start',
        routes: [
          GoRoute(
            path: '/start',
            builder: (context, _) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    await context.push('/boutique/vin');
                    opened.add(Uri.parse('/back'));
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
          GoRoute(path: '/boutique/vin', builder: (_, _) => const VinSearchPage()),
          GoRoute(
            path: '/boutique/recherche',
            builder: (_, s) {
              opened.add(s.uri);
              return const Text('résultats');
            },
          ),
        ],
      );
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(text)),
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('typed VIN → brand, year choice, model → compatible parts', (tester) async {
      await pump(tester);
      expect(find.text('Recherche par VIN'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'lgxce4cb2p0123456');
      await tester.pump();
      expect(find.text('17/17'), findsOneWidget);
      await tester.tap(find.text('Identifier mon véhicule'));
      await tester.pumpAndSettle();
      verify(() => catalogue.lookupVin(_vin)).called(1);
      expect(find.text('Byd'), findsNothing);
      expect(find.text('BYD'), findsOneWidget);
      expect(find.text('BYD Auto · Chine'), findsOneWidget);
      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
      expect(find.text('Année modèle : laquelle ?'), findsOneWidget);
      expect(find.text('Choisissez votre modèle'), findsOneWidget);

      await tester.ensureVisible(find.bySemanticsLabel(RegExp('^Atto 3')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Atto 3')));
      await tester.pumpAndSettle();
      expect(find.text('résultats'), findsOneWidget);
      final uri = opened.single;
      expect(uri.queryParameters, {'marque': 'b-byd', 'modele': 'm-atto', 'annee': '2023'});
    });

    testWidgets('recognised model: one tap confirms it and opens its parts', (tester) async {
      when(() => catalogue.lookupVin(any())).thenAnswer(
        (_) async => const VinLookup(
          vin: _vin,
          valid: true,
          wmi: 'LGX',
          country: 'Chine',
          years: [2023, 1993],
          brandId: 'b-byd',
          brandName: 'BYD',
          models: [
            FacetModel(id: 'm-dolphin', name: 'Dolphin', productCount: 4),
            FacetModel(id: 'm-atto', name: 'Atto 3', productCount: 12),
          ],
          suggestion: VinSuggestion(modelId: 'm-dolphin', confidence: 'learned', vins: 3),
        ),
      );
      await pump(tester);
      await tester.enterText(find.byType(TextField), _vin);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('Reconnu grâce à 3 véhicules au même code'), findsOneWidget);
      expect(find.text('BYD Dolphin'), findsOneWidget);
      expect(find.text('Ce n\'est pas lui ? Choisissez votre modèle'), findsOneWidget);
      await tester.ensureVisible(find.text('Oui, c\'est mon véhicule'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oui, c\'est mon véhicule'));
      await tester.pumpAndSettle();
      expect(opened.single.queryParameters, {'marque': 'b-byd', 'modele': 'm-dolphin', 'annee': '2023'});
      final saved = verify(() => account.addVehicle(captureAny())).captured.single as VehicleInput;
      expect(saved.vehicleModelId, 'm-dolphin');
      expect(saved.vin, _vin);
    });

    testWidgets('returning from the parts goes back to where the VIN search was opened', (tester) async {
      await pump(tester);
      await tester.enterText(find.byType(TextField), _vin);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.bySemanticsLabel(RegExp('^Dolphin')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Dolphin')));
      await tester.pumpAndSettle();
      expect(opened.single.queryParameters['modele'], 'm-dolphin');
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.pop();
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('unknown maker: send the VIN to Allô Kickas instead', (tester) async {
      when(() => catalogue.lookupVin(any()))
          .thenAnswer((_) async => const VinLookup(vin: _vin, valid: true, wmi: 'ZZZ', years: [2020]));
      await pump(tester);
      await tester.enterText(find.byType(TextField), _vin);
      await tester.pump();
      await tester.tap(find.text('Identifier mon véhicule'));
      await tester.pumpAndSettle();
      expect(find.text('Constructeur non reconnu'), findsOneWidget);
      expect(find.textContaining('code ZZZ'), findsOneWidget);
      expect(find.byIcon(Icons.verified_rounded), findsNothing);
      expect(find.text('Envoyer mon VIN à Allô Kickas'), findsOneWidget);
      expect(vinHelpMessage(_vin), contains(_vin));
    });

    testWidgets('server says invalid: its message is shown under the field', (tester) async {
      when(() => catalogue.lookupVin(any()))
          .thenAnswer((_) async => const VinLookup(vin: _vin, valid: false, error: 'Un VIN compte 17 caractères.'));
      await pump(tester);
      await tester.enterText(find.byType(TextField), _vin);
      await tester.pump();
      await tester.tap(find.text('Identifier mon véhicule'));
      await tester.pumpAndSettle();
      expect(find.text('Un VIN compte 17 caractères.'), findsOneWidget);
      expect(find.text('Choisissez votre modèle'), findsNothing);
    });

    testWidgets('no overflow on a small phone with large text', (tester) async {
      await pump(tester, size: const Size(320, 640), text: 1.4);
      await tester.enterText(find.byType(TextField), _vin);
      await tester.pump();
      await tester.ensureVisible(find.text('Identifier mon véhicule'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Identifier mon véhicule'));
      await tester.pumpAndSettle();
      expect(find.text('Choisissez votre modèle'), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('opened from the garage, the match comes back to the caller', (tester) async {
      await sl.reset();
      sl
        ..registerSingleton<CatalogueRepository>(catalogue)
        ..registerSingleton<AccountRepository>(account)
        ..registerSingleton<VinPhotoReader>(photos);
      VinMatch? got;
      final router = GoRouter(
        initialLocation: '/garage',
        routes: [
          GoRoute(
            path: '/garage',
            builder: (context, _) => Scaffold(
              body: TextButton(
                onPressed: () async => got = await context.push<VinMatch>('/boutique/vin?retour=1'),
                child: const Text('par vin'),
              ),
            ),
          ),
          GoRoute(
            path: '/boutique/vin',
            builder: (_, s) => VinSearchPage(returnMatch: s.uri.queryParameters['retour'] == '1'),
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.tap(find.text('par vin'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), _vin);
      await tester.pump();
      await tester.tap(find.text('Identifier mon véhicule'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.bySemanticsLabel(RegExp('^Atto 3')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Atto 3')));
      await tester.pumpAndSettle();
      expect(find.text('par vin'), findsOneWidget);
      expect(got?.label, 'BYD Atto 3 2023');
    });
  });
}
