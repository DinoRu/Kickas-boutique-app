import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/features/cart/domain/entities/checkout.dart';
import 'package:gocab_mobile/features/cart/presentation/bloc/checkout_cubit.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  late MockCartRepository repo;
  const placed = PlacedOrder(id: 'o1', orderNumber: 'CMD-2026-0099');
  const point = PickupPoint(id: 'pp1', name: 'Cocody', city: 'Abidjan', acceptsCash: true);
  const seeded = CheckoutState(pickupPoints: [point], fulfillment: Fulfillment.pickup, pickupPointId: 'pp1');

  setUpAll(
    () =>
        registerFallbackValue(const CheckoutInput(fulfillment: Fulfillment.pickup, paymentMethod: PaymentMethod.cash)),
  );
  setUp(() => repo = MockCartRepository());

  blocTest<CheckoutCubit, CheckoutState>(
    'buy now orders only that part and never touches the cart checkout',
    setUp: () => when(() => repo.buyNow('p1', 2, any())).thenAnswer((_) async => placed),
    build: () => CheckoutCubit(repo, buyNow: const BuyNowItem(productId: 'p1', quantity: 2, unitPriceTtc: 17700)),
    seed: () => seeded,
    act: (c) => c.submit(),
    verify: (c) {
      expect(c.state.placed, placed);
      final input = verify(() => repo.buyNow('p1', 2, captureAny())).captured.single as CheckoutInput;
      expect(input.toJson()['pickup_point_id'], 'pp1');
      verifyNever(() => repo.checkout(any()));
    },
  );

  blocTest<CheckoutCubit, CheckoutState>(
    'without buy now the whole cart is ordered',
    setUp: () => when(() => repo.checkout(any())).thenAnswer((_) async => placed),
    build: () => CheckoutCubit(repo),
    seed: () => seeded,
    act: (c) => c.submit(),
    verify: (_) {
      verify(() => repo.checkout(any())).called(1);
      verifyNever(() => repo.buyNow(any(), any(), any()));
    },
  );

  group('no saved address (new customer)', () {
    const home = DeliveryAddress(
      id: 'a1',
      label: 'Maison',
      recipient: 'Kouassi',
      phone: '0758123456',
      city: 'Abidjan',
      area: 'Cocody',
      isDefault: true,
    );

    test('delivery is blocked with a clear way out', () {
      const s = CheckoutState(fulfillment: Fulfillment.delivery);
      expect(s.blocker, 'Ajoutez une adresse de livraison, ou choisissez le retrait.');
    });

    blocTest<CheckoutCubit, CheckoutState>(
      'an address added from the checkout is selected and unblocks the order',
      setUp: () => when(() => repo.checkout(any())).thenAnswer((_) async => placed),
      build: () => CheckoutCubit(repo),
      seed: () => const CheckoutState(fulfillment: Fulfillment.delivery),
      act: (c) async {
        c.addressesUpdated(const [home]);
        await c.submit();
      },
      verify: (c) {
        expect(c.state.addressId, 'a1');
        final input = verify(() => repo.checkout(captureAny())).captured.single as CheckoutInput;
        expect(input.toJson()['address_id'], 'a1');
        expect(c.state.placed, placed);
      },
    );

    blocTest<CheckoutCubit, CheckoutState>(
      'an unexpected answer while loading shows an error instead of an endless spinner',
      setUp: () {
        when(() => repo.pickupPoints()).thenThrow(const FormatException('bad'));
        when(() => repo.addresses()).thenAnswer((_) async => const []);
      },
      build: () => CheckoutCubit(repo),
      act: (c) => c.load(),
      verify: (c) => expect(c.state.status.isFailure, isTrue),
    );
  });

  test('buy now total is unit price times quantity', () {
    expect(const BuyNowItem(productId: 'p1', quantity: 3, unitPriceTtc: 1000).totalTtc, 3000);
    expect(const BuyNowItem(productId: 'p1', quantity: 3).totalTtc, isNull);
  });
}
