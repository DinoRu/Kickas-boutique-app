import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/features/cart/domain/entities/cart.dart';
import 'package:gocab_mobile/features/cart/domain/entities/checkout.dart';
import 'package:gocab_mobile/features/cart/domain/repositories/cart_repository.dart';
import 'package:gocab_mobile/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:gocab_mobile/features/cart/presentation/bloc/checkout_cubit.dart';
import 'package:gocab_mobile/features/cart/presentation/pages/cart_page.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

const _filter = CartLine(
  itemId: 'f',
  reference: 'BOS-1',
  designation: 'Filtre à huile',
  unitPrice: 6500,
  quantity: 3,
  lineTotal: 19500,
  stockQuantity: 20,
  listUnitPrice: 7000,
  nextTierMinQty: 5,
  nextTierPriceTtc: 6000,
);
const _plug = CartLine(
  itemId: 'p',
  reference: 'NGK-1',
  designation: 'Bougie',
  unitPrice: 3500,
  quantity: 2,
  lineTotal: 7000,
  stockQuantity: 9,
);
const _cart = Cart(lines: [_filter, _plug], itemCount: 5, totalTtc: 26500, canCheckout: true, isPro: true);
const _home = DeliveryAddress(
  id: 'a',
  label: 'Maison',
  recipient: 'K',
  phone: '07',
  city: 'Abidjan',
  area: 'Cocody',
  isDefault: true,
);

void main() {
  late MockCartRepository repo;

  setUpAll(() {
    registerFallbackValue(
      const CheckoutInput(fulfillment: Fulfillment.delivery, paymentMethod: PaymentMethod.mobileMoney),
    );
    return initializeDateFormatting('fr_FR');
  });

  setUp(() async {
    repo = MockCartRepository();
    when(() => repo.fetch()).thenAnswer((_) async => _cart);
    when(() => repo.addresses()).thenAnswer((_) async => const [_home]);
    when(() => repo.remove(any())).thenAnswer((_) async => const Cart(lines: [_plug], itemCount: 2));
    when(() => repo.add(any(), any())).thenAnswer((_) async => _cart);
    when(() => repo.setQuantity(any(), any())).thenAnswer((_) async => _cart);
    await sl.reset();
    sl.registerSingleton<CartRepository>(repo);
  });

  tearDown(sl.reset);

  Future<CartBloc> pump(WidgetTester tester) async {
    final bloc = CartBloc(repo)..add(const CartLoaded());
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: const MaterialApp(home: CartPage()),
      ),
    );
    await tester.pump();
    await tester.pump();
    return bloc;
  }

  group('selection', () {
    test('everything starts selected; unchecking one changes count, total and ids', () {
      const all = CartState(cart: _cart);
      expect(all.allSelected, isTrue);
      expect(all.selectedIds, isNull); // tout le panier
      expect(all.selectedCount, 5);
      expect(all.selectedSavings, 1500); // (7000 − 6500) × 3

      const some = CartState(cart: _cart, deselected: {'f'});
      expect(some.selectedIds, ['p']);
      expect(some.selectedCount, 2);
      expect(some.selectedTotal, 7000);
      expect(some.selectedSavings, 0);
    });

    blocTest<CartBloc, CartState>(
      'toggle one, then « Tout »',
      build: () => CartBloc(repo),
      seed: () => const CartState(cart: _cart),
      act: (b) => b
        ..add(const CartLineToggled('p'))
        ..add(const CartAllToggled(false))
        ..add(const CartAllToggled(true)),
      expect: () => [
        const CartState(cart: _cart, deselected: {'p'}),
        const CartState(cart: _cart, deselected: {'f', 'p'}),
        const CartState(cart: _cart),
      ],
    );

    blocTest<CartBloc, CartState>(
      'removing the selection only removes checked items',
      build: () => CartBloc(repo),
      seed: () => const CartState(cart: _cart, deselected: {'p'}),
      act: (b) => b.add(const CartSelectedRemoved()),
      verify: (b) {
        verify(() => repo.remove('f')).called(1);
        verifyNever(() => repo.remove('p'));
        expect(b.state.cart.lines.single.itemId, 'p');
        expect(b.state.deselected, {'p'});
      },
    );

    test('checkout sends only the checked items', () async {
      when(() => repo.checkout(any(), itemIds: any(named: 'itemIds')))
          .thenAnswer((_) async => const PlacedOrder(id: 'o', orderNumber: 'CMD-1'));
      when(() => repo.pickupPoints()).thenAnswer((_) async => const []);
      final cubit = CheckoutCubit(repo, itemIds: const ['p']);
      await cubit.load();
      await cubit.submit();
      verify(() => repo.checkout(any(), itemIds: ['p'])).called(1);
    });
  });

  testWidgets('shows the address, the selection bar and « Commander · N »', (tester) async {
    await pump(tester);
    expect(find.text('Livraison à'), findsOneWidget);
    expect(find.text('Cocody, Abidjan'), findsOneWidget);
    expect(find.text('Tout (2)'), findsOneWidget);
    expect(find.text('Commander · 5'), findsOneWidget);
    expect(find.text('Acheter'), findsNWidgets(2));
  });

  testWidgets('unchecking an item updates the checkout button', (tester) async {
    await pump(tester);
    await tester.tap(find.bySemanticsLabel('Article sélectionné').first);
    await tester.pump();
    expect(find.text('Commander · 2'), findsOneWidget);
    expect(find.text('Tout sélectionner'), findsOneWidget);
  });

  testWidgets('removing an item offers « Annuler », which puts it back', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Plus d\'actions').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retirer du panier').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    verify(() => repo.remove('f')).called(1);
    await tester.tap(find.text('Annuler'));
    await tester.pump();
    verify(() => repo.add('f', 3)).called(1);
  });

  testWidgets('the tier tag sets the quantity that unlocks the lower price', (tester) async {
    await pump(tester);
    await tester.tap(find.textContaining('Dès 5'));
    await tester.pump();
    verify(() => repo.setQuantity('f', 5)).called(1);
  });

  testWidgets('empty cart invites to browse the catalogue', (tester) async {
    when(() => repo.fetch()).thenAnswer((_) async => const Cart());
    await pump(tester);
    expect(find.text('Votre panier est vide'), findsOneWidget);
    expect(find.text('Parcourir le catalogue'), findsOneWidget);
  });
}
