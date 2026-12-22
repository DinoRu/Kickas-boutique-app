import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/features/cart/data/models/cart_mappers.dart';
import 'package:gocab_mobile/features/cart/domain/entities/cart.dart';
import 'package:gocab_mobile/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  late MockCartRepository repo;
  const line = CartLine(itemId: 'p1', reference: 'R1', designation: 'Filtre', quantity: 2);
  const cart = Cart(lines: [line], itemCount: 2, totalTtc: 23600, canCheckout: true);

  setUp(() => repo = MockCartRepository());

  blocTest<CartBloc, CartState>(
    'adding an item updates the cart and shows a notice',
    setUp: () => when(() => repo.add('p1', 2)).thenAnswer((_) async => cart),
    build: () => CartBloc(repo),
    act: (b) => b.add(const CartItemAdded('p1', quantity: 2)),
    expect: () => [
      isA<CartState>().having((s) => s.busyItems, 'busy', {'p1'}),
      isA<CartState>()
          .having((s) => s.count, 'count', 2)
          .having((s) => s.busyItems, 'busy', isEmpty)
          .having((s) => s.notice?.message, 'notice', 'Ajouté au panier'),
    ],
  );

  blocTest<CartBloc, CartState>(
    'API errors are surfaced without losing the cart',
    setUp: () =>
        when(() => repo.setQuantity('p1', 99)).thenThrow(const AppException('Stock insuffisant', statusCode: 400)),
    build: () => CartBloc(repo),
    seed: () => const CartState(cart: cart),
    act: (b) => b.add(const CartQuantityChanged('p1', 99)),
    skip: 1,
    expect: () => [
      isA<CartState>()
          .having((s) => s.cart, 'cart', cart)
          .having((s) => s.notice?.isError, 'error', true)
          .having((s) => s.notice?.message, 'message', 'Stock insuffisant'),
    ],
  );

  blocTest<CartBloc, CartState>(
    'quantity 0 removes the line',
    setUp: () => when(() => repo.remove('p1')).thenAnswer((_) async => Cart.empty),
    build: () => CartBloc(repo),
    seed: () => const CartState(cart: cart),
    act: (b) => b.add(const CartQuantityChanged('p1', 0)),
    verify: (_) => verify(() => repo.remove('p1')).called(1),
  );

  test('maps the API cart payload', () {
    final c = CartMappers.cart({
      'is_pro': false,
      'pro_savings_ttc': '0',
      'lines': [
        {
          'item_id': 'p1',
          'reference': 'R1',
          'designation': 'Filtre',
          'thumbnail_url': null,
          'unit_price': '10000.00',
          'quantity': 2,
          'line_total': '20000.00',
          'stock_quantity': 5,
          'delivery_days': 1,
          'available': true,
          'issue': null,
          'next_tier': {'min_qty': 10, 'price': '9000', 'price_ttc': '10620'},
        },
      ],
      'item_count': 2,
      'total_ht': '20000',
      'vat': '3600',
      'total_ttc': '23600',
      'estimated_delivery_days': 1,
      'can_checkout': true,
    });
    expect(c.totalTtc, 23600);
    expect(c.lines.single.nextTierMinQty, 10);
    expect(c.quantityOf('p1'), 2);
  });
}
