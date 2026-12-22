import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/features/cart/domain/entities/checkout.dart';
import 'package:gocab_mobile/features/location/domain/delivery_location.dart';
import 'package:gocab_mobile/features/location/presentation/bloc/location_cubit.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  group('nearestCommune', () {
    test('finds the commune around a position', () {
      expect(nearestCommune(5.36, -3.975)?.name, 'Cocody');
      expect(nearestCommune(5.34, -4.09)?.name, 'Yopougon');
    });

    test('is null outside Greater Abidjan (Bouaké)', () {
      expect(nearestCommune(7.69, -5.03), isNull);
    });
  });

  group('LocationCubit', () {
    late MockCartRepository cart;
    late MockLocationStore store;
    late MockPositionProvider position;
    const home = DeliveryAddress(
      id: 'a1',
      label: 'Maison',
      recipient: 'Awa',
      phone: '07',
      city: 'Abidjan',
      area: 'Marcory',
      isDefault: true,
    );

    setUpAll(() => registerFallbackValue(const DeliveryLocation(area: '', city: '', source: LocationSource.manual)));
    setUp(() {
      cart = MockCartRepository();
      store = MockLocationStore();
      position = MockPositionProvider();
      when(() => store.write(any())).thenAnswer((_) async {});
      when(() => cart.addresses()).thenAnswer((_) async => const [home]);
    });

    blocTest<LocationCubit, LocationState>(
      'falls back to the default address when nothing was chosen',
      setUp: () => when(() => store.read()).thenAnswer((_) async => null),
      build: () => LocationCubit(cart, store, position),
      act: (c) => c.load(),
      verify: (c) {
        expect(c.state.location?.label, 'Marcory, Abidjan');
        expect(c.state.ready, isTrue);
      },
    );

    blocTest<LocationCubit, LocationState>(
      'keeps the commune the client chose',
      setUp: () => when(
        () => store.read(),
      ).thenAnswer((_) async => const DeliveryLocation(area: 'Cocody', city: 'Abidjan', source: LocationSource.manual)),
      build: () => LocationCubit(cart, store, position),
      act: (c) => c.load(),
      verify: (c) => expect(c.state.location?.area, 'Cocody'),
    );

    blocTest<LocationCubit, LocationState>(
      'device position picks the nearest commune and saves it',
      setUp: () => when(() => position.current()).thenAnswer((_) async => (lat: 5.30, lng: -4.01)),
      build: () => LocationCubit(cart, store, position),
      act: (c) => c.useDevicePosition(),
      verify: (c) {
        expect(c.state.location?.area, 'Treichville');
        expect(c.state.location?.source, LocationSource.gps);
        verify(() => store.write(any())).called(1);
      },
    );

    blocTest<LocationCubit, LocationState>(
      'a refused permission is explained and nothing is saved',
      setUp: () => when(() => position.current()).thenThrow(const AppException('Localisation refusée')),
      build: () => LocationCubit(cart, store, position),
      act: (c) => c.useDevicePosition(),
      verify: (c) {
        expect(c.state.error, 'Localisation refusée');
        expect(c.state.locating, isFalse);
        verifyNever(() => store.write(any()));
      },
    );
  });
}
