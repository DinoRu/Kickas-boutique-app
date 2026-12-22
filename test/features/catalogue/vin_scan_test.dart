import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/features/account/domain/repositories/account_repository.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/vin_lookup.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/vin_text.dart';
import 'package:gocab_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';
import 'package:gocab_mobile/features/catalogue/presentation/vin/bloc/vin_cubit.dart';
import 'package:gocab_mobile/features/catalogue/presentation/vin/pages/vin_search_page.dart';
import 'package:gocab_mobile/shared/device/vin_photo_reader.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

// Chiffre de contrôle juste (exemple classique de la norme).
const _checked = '1M8GDM9AXKP042788';
const _toyota = 'JTDBR32E720012345';
const _renault = 'VF1RFB00X12345678';

List<String> _vins(PhotoText p) => [for (final c in findVins(p)) c.vin];

void main() {
  group('findVins', () {
    test('carte grise: field E line among other numbers', () {
      final found = _vins(
        const PhotoText(
          lines: [
            'RÉPUBLIQUE DE CÔTE D\'IVOIRE',
            'CERTIFICAT D\'IMMATRICULATION',
            'A 1234 AB 01',
            'B 12/03/2019',
            'E VF1RFB00X12345678',
            'Tél. 0707123456',
          ],
        ),
      );
      expect(found.first, _renault);
      expect(found, hasLength(1));
    });

    test('VIN read in pieces is joined back', () {
      expect(_vins(const PhotoText(lines: ['VIN', 'JTDBR32E7 20012345'])), [_toyota]);
    });

    test('O, I and Q read instead of 0 and 1 are corrected', () {
      expect(_vins(const PhotoText(lines: ['JTDBR32E72OO12345'])), [_toyota]);
      expect(_vins(const PhotoText(lines: ['IM8GDM9AXKPO42788'])), [_checked]);
    });

    test('label glued to the number: « VIN:… », « E.… »', () {
      expect(_vins(const PhotoText(lines: ['VIN:1M8GDM9AXKP042788'])), [_checked]);
      expect(_vins(const PhotoText(lines: ['EVF1RFB00X12345678'])), [_renault]);
    });

    test('door-jamb barcode, with the « I » import marker', () {
      final found = findVins(const PhotoText(barcodes: ['I1M8GDM9AXKP042788']));
      expect(found.single.vin, _checked);
      expect(found.single.fromBarcode, isTrue);
      expect(found.single.checksumOk, isTrue);
    });

    test('nothing that looks like a VIN: phone numbers, dates, words', () {
      expect(
        _vins(const PhotoText(lines: ['0707123456 0102030405 0505', '12/03/2019', 'CERTIFICATDIMMATRICULATION'])),
        isEmpty,
      );
    });

    test('a number with a right check digit comes first', () {
      final found = findVins(const PhotoText(lines: [_toyota, _checked]));
      expect(found.first.vin, _checked);
      expect(found.first.checksumOk, isTrue);
    });

    test('vinChecksumOk', () {
      expect(vinChecksumOk(_checked), isTrue);
      expect(vinChecksumOk(_toyota), isFalse);
      expect(vinChecksumOk('123'), isFalse);
    });
  });

  late MockCatalogueRepository catalogue;
  late MockAccountRepository account;
  late MockVinPhotoReader photos;

  VinLookup lookup(String vin) =>
      VinLookup(vin: vin, valid: true, wmi: vin.substring(0, 3), years: const [2019], brandName: 'Toyota');

  setUp(() {
    catalogue = MockCatalogueRepository();
    account = MockAccountRepository();
    photos = MockVinPhotoReader();
    when(() => catalogue.lookupVin(any())).thenAnswer((i) async => lookup(i.positionalArguments.first as String));
    when(() => photos.pick(camera: any(named: 'camera'))).thenAnswer((_) async => '/tmp/vin.jpg');
  });

  group('VinCubit.scan', () {
    blocTest<VinCubit, VinState>(
      'one VIN on the photo: it fills the field and the lookup starts',
      setUp: () => when(() => photos.read(any())).thenAnswer((_) async => const PhotoText(lines: ['E $_renault'])),
      build: () => VinCubit(catalogue, account, photos),
      act: (c) => c.scan(camera: true),
      verify: (c) {
        expect(c.state.text, _renault);
        expect(c.state.fromPhoto, isTrue);
        expect(c.state.result?.vin, _renault);
        verify(() => catalogue.lookupVin(_renault)).called(1);
      },
    );

    blocTest<VinCubit, VinState>(
      'several numbers, none sure: the client chooses, then the lookup starts',
      setUp: () => when(() => photos.read(any())).thenAnswer((_) async => const PhotoText(lines: [_toyota, _renault])),
      build: () => VinCubit(catalogue, account, photos),
      act: (c) async {
        await c.scan(camera: false);
        expect(c.state.candidates, containsAll([_toyota, _renault]));
        verifyNever(() => catalogue.lookupVin(any()));
        await c.pickCandidate(_toyota);
      },
      verify: (c) {
        expect(c.state.text, _toyota);
        expect(c.state.candidates, isEmpty);
        verify(() => catalogue.lookupVin(_toyota)).called(1);
      },
    );

    blocTest<VinCubit, VinState>(
      'a right check digit is taken without asking',
      setUp: () => when(() => photos.read(any())).thenAnswer((_) async => const PhotoText(lines: [_toyota, _checked])),
      build: () => VinCubit(catalogue, account, photos),
      act: (c) => c.scan(camera: true),
      verify: (c) => expect(c.state.text, _checked),
    );

    blocTest<VinCubit, VinState>(
      'no VIN on the photo: advice to retake it',
      setUp: () => when(() => photos.read(any())).thenAnswer((_) async => const PhotoText(lines: ['KICKAS'])),
      build: () => VinCubit(catalogue, account, photos),
      act: (c) => c.scan(camera: true),
      verify: (c) {
        expect(c.state.error, startsWith('Aucun VIN trouvé'));
        expect(c.state.scanning, isFalse);
      },
    );

    blocTest<VinCubit, VinState>(
      'cancelled photo: nothing changes',
      setUp: () => when(() => photos.pick(camera: any(named: 'camera'))).thenAnswer((_) async => null),
      build: () => VinCubit(catalogue, account, photos),
      act: (c) => c.scan(camera: true),
      expect: () => const <VinState>[],
    );

    blocTest<VinCubit, VinState>(
      'camera refused: the message says how to allow it',
      setUp: () =>
          when(() => photos.pick(camera: any(named: 'camera')))
              .thenThrow(const VinPhotoException('Autorisez-le dans les réglages du téléphone.')),
      build: () => VinCubit(catalogue, account, photos),
      act: (c) => c.scan(camera: true),
      verify: (c) => expect(c.state.error, contains('réglages')),
    );

    blocTest<VinCubit, VinState>(
      'typing after a scan drops the « read on the photo » note',
      setUp: () => when(() => photos.read(any())).thenAnswer((_) async => const PhotoText(lines: [_renault])),
      build: () => VinCubit(catalogue, account, photos),
      act: (c) async {
        await c.scan(camera: true);
        c.setText('VF1RFB00X1234567');
      },
      verify: (c) => expect(c.state.fromPhoto, isFalse),
    );
  });

  group('page', () {
    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await sl.reset();
      sl
        ..registerSingleton<CatalogueRepository>(catalogue)
        ..registerSingleton<AccountRepository>(account)
        ..registerSingleton<VinPhotoReader>(photos);
      await tester.pumpWidget(const MaterialApp(home: VinSearchPage()));
    }

    testWidgets('scan → camera → VIN in the field → vehicle identified', (tester) async {
      when(() => photos.read(any())).thenAnswer((_) async => const PhotoText(lines: ['E $_renault']));
      await pump(tester);
      await tester.tap(find.text('Scanner mon VIN'));
      await tester.pumpAndSettle();
      expect(find.text('Choisir dans mes photos'), findsOneWidget);
      await tester.tap(find.text('Prendre une photo'));
      await tester.pumpAndSettle();
      verify(() => photos.pick(camera: true)).called(1);
      expect(find.widgetWithText(TextField, _renault), findsOneWidget);
      expect(find.text('Lu sur la photo : comparez-le à votre carte grise.'), findsOneWidget);
      expect(find.text('Toyota'), findsOneWidget);
    });

    testWidgets('several numbers: tapping one fills the field', (tester) async {
      when(() => photos.read(any())).thenAnswer((_) async => const PhotoText(lines: [_toyota, _renault]));
      await pump(tester);
      await tester.tap(find.text('Scanner mon VIN'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choisir dans mes photos'));
      await tester.pumpAndSettle();
      verify(() => photos.pick(camera: false)).called(1);
      expect(find.text('Plusieurs numéros lus sur la photo. Lequel est votre VIN ?'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, _toyota));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, _toyota), findsOneWidget);
      expect(find.text('Plusieurs numéros lus sur la photo. Lequel est votre VIN ?'), findsNothing);
      verify(() => catalogue.lookupVin(_toyota)).called(1);
    });

    testWidgets('nothing found: advice under the field', (tester) async {
      when(() => photos.read(any())).thenAnswer((_) async => const PhotoText());
      await pump(tester);
      await tester.tap(find.text('Scanner mon VIN'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prendre une photo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Aucun VIN trouvé'), findsOneWidget);
    });
  });
}
