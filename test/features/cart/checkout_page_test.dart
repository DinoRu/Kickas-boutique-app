import 'package:gocab_mobile/core/push/push_registrar.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/features/cart/domain/entities/cart.dart';
import 'package:gocab_mobile/features/cart/domain/entities/checkout.dart';
import 'package:gocab_mobile/features/cart/domain/repositories/cart_repository.dart';
import 'package:gocab_mobile/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:gocab_mobile/features/cart/presentation/pages/checkout_page.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

const _cart = Cart(
  lines: [
    CartLine(itemId: 'a', reference: 'R1', designation: 'Plaquettes', unitPrice: 24000, quantity: 1, lineTotal: 24000),
    CartLine(itemId: 'b', reference: 'R2', designation: 'Filtre', unitPrice: 6500, quantity: 2, lineTotal: 13000),
  ],
  itemCount: 3,
  totalTtc: 37000,
  canCheckout: true,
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
    when(() => repo.addresses()).thenAnswer(
      (_) async => const [
        DeliveryAddress(
          id: 'h',
          label: 'Maison',
          recipient: 'K',
          phone: '07',
          city: 'Abidjan',
          area: 'Cocody',
          isDefault: true,
        ),
      ],
    );
    when(
      () => repo.pickupPoints(),
    ).thenAnswer((_) async => const [PickupPoint(id: 'p', name: 'Relais Adjamé', city: 'Abidjan', acceptsCash: true)]);
    when(() => repo.checkout(any(), itemIds: any(named: 'itemIds')))
        .thenAnswer((_) async => const PlacedOrder(id: 'o', orderNumber: 'CMD-1'));
    await sl.reset();
    sl.registerSingleton<CartRepository>(repo);
    final push = MockPushMessaging();
    when(push.start).thenAnswer((_) async => false);
    sl.registerSingleton(PushRegistrar(push, MockApiClient()));
  });

  tearDown(sl.reset);

  Future<CartBloc> pump(WidgetTester tester, {Set<String> deselected = const {}}) async {
    tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final bloc = CartBloc(repo)..add(const CartLoaded());
    await tester.pump();
    for (final id in deselected) {
      bloc.add(CartLineToggled(id));
    }
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp.router(
          routerConfig: GoRouter(
            routes: [
              GoRoute(path: '/', builder: (_, _) => const CheckoutPage()),
              GoRoute(
                path: '/boutique/commandes/:id',
                builder: (_, s) => Text(
                  'Commande ${s.pathParameters['id']}${s.uri.queryParameters['payer'] == '1' ? ' · paiement' : ''}',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return bloc;
  }

  testWidgets('shows the checked items only, and needs the terms before ordering', (tester) async {
    await pump(tester, deselected: {'a'});
    expect(find.text('2 articles · 13 000 FCFA'), findsOneWidget);
    expect(find.text('Cocody, Abidjan'), findsOneWidget);
    expect(find.text('Acceptez les conditions de vente pour commander.'), findsOneWidget);

    await tester.tap(find.text('Passer la commande'));
    await tester.pump();
    verifyNever(() => repo.checkout(any(), itemIds: any(named: 'itemIds')));

    await tester.tap(find.bySemanticsLabel('J\'accepte les conditions de vente'));
    await tester.pump();
    await tester.tap(find.text('Passer la commande'));
    await tester.pump();
    verify(() => repo.checkout(any(), itemIds: ['b'])).called(1);
    await tester.pumpAndSettle();
    // « Maintenant » (par défaut) : la commande s'ouvre sur le paiement.
    expect(find.text('Commande o · paiement'), findsOneWidget);
  });

  testWidgets('cash « Au retrait » is only offered at a pickup point that takes it', (tester) async {
    await pump(tester);
    expect(find.text('Au retrait : uniquement en point relais.'), findsOneWidget);
    // Moyens acceptés par Kickas : Wave et Orange Money, ou espèces.
    expect(find.text('Wave'), findsOneWidget);
    expect(find.text('Orange Money'), findsOneWidget);
    expect(find.textContaining('MTN'), findsNothing);
    expect(find.textContaining('Moov'), findsNothing);
    await tester.tap(find.text('Au retrait'));
    await tester.pump();
    expect(find.text('Moyen de paiement'), findsOneWidget, reason: 'disabled with home delivery');
    await tester.tap(find.text('Point relais'));
    await tester.pump();
    expect(find.text('Relais Adjamé'), findsOneWidget);
    await tester.tap(find.text('À la livraison'));
    await tester.pump();
    expect(find.text('Moyen de paiement'), findsOneWidget, reason: 'disabled at a pickup point');
    await tester.tap(find.text('Au retrait'));
    await tester.pump();
    expect(find.text('Paiement au retrait'), findsOneWidget);
    expect(find.text('Wave'), findsNothing);
  });

  testWidgets('« À la livraison » orders with cash paid to the courier', (tester) async {
    await pump(tester);
    for (final label in ['Maintenant', 'Au retrait', 'À la livraison']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('À la livraison'));
    await tester.pump();
    expect(find.text('Paiement à la livraison'), findsOneWidget);
    expect(find.textContaining('Vous payez en espèces au livreur'), findsOneWidget);
    expect(find.text('Wave'), findsNothing);

    await tester.tap(find.bySemanticsLabel('J\'accepte les conditions de vente'));
    await tester.pump();
    await tester.tap(find.text('Passer la commande'));
    await tester.pump();
    final input =
        verify(() => repo.checkout(captureAny(), itemIds: any(named: 'itemIds'))).captured.single as CheckoutInput;
    expect(input.fulfillment, Fulfillment.delivery);
    expect(input.paymentMethod, PaymentMethod.cash);
    expect(input.paymentOperator, isNull);
    // Rien à payer maintenant : la commande s'ouvre sans lancer de paiement.
    await tester.pumpAndSettle();
    expect(find.text('Commande o'), findsOneWidget);
  });
}
