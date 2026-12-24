import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/features/orders/domain/entities/order.dart';
import 'package:gocab_mobile/features/orders/domain/repositories/orders_repository.dart';
import 'package:gocab_mobile/features/orders/presentation/pages/order_detail_page.dart';
import 'package:gocab_mobile/features/orders/presentation/widgets/order_items_grid.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

const _unpaid = Order(
  id: 'o1',
  orderNumber: 'CMD-2026-0050',
  status: OrderStatus.pending,
  paymentMethod: 'mobile_money',
  paymentOperator: 'wave',
  totalTtc: 24000,
  lines: [OrderLine(id: 'l', reference: 'BP-1', designation: 'Plaquettes avant', quantity: 1)],
);

const _paid = Order(
  id: 'o1',
  orderNumber: 'CMD-2026-0050',
  status: OrderStatus.pending,
  paymentMethod: 'mobile_money',
  paymentOperator: 'wave',
  paymentStatus: OrderPaymentStatus.paid,
  totalTtc: 24000,
);

const _testSession = PaymentSession(
  url: 'http://localhost:3000/boutique/paiement/simulation?tx=GC123',
  transactionId: 'GC123',
);

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  late MockOrdersRepository repo;

  Future<void> pump(WidgetTester tester, Order order, {bool payNow = false}) async {
    repo = MockOrdersRepository();
    when(() => repo.get('o1')).thenAnswer((_) async => order);
    when(() => repo.startPayment('o1', operator: any(named: 'operator'))).thenAnswer((_) async => _testSession);
    when(() => repo.simulatePayment('GC123', any())).thenAnswer((_) async => _paid);
    await sl.reset();
    sl.registerSingleton<OrdersRepository>(repo);
    await tester.pumpWidget(
      MaterialApp(
        home: OrderDetailPage(orderId: 'o1', payNow: payNow),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('a session pointing to the server simulation page is a test payment', () {
    expect(_testSession.isTest, isTrue);
    expect(const PaymentSession(url: 'https://checkout.cinetpay.com/payment/abc', transactionId: 't').isTest, isFalse);
  });

  testWidgets('« Payer maintenant » at checkout opens the payment in the app, no web login', (tester) async {
    await pump(tester, _unpaid, payNow: true);
    verify(() => repo.startPayment('o1', operator: 'wave')).called(1);
    expect(find.text('Payer avec Wave'), findsOneWidget);
    expect(find.text('Commande CMD-2026-0050'), findsOneWidget);

    await tester.tap(find.text('Confirmer le paiement'));
    await tester.pumpAndSettle();
    verify(() => repo.simulatePayment('GC123', 'success')).called(1);
    expect(find.text('Paiement reçu, merci !'), findsOneWidget);
    expect(find.text('Payer avec Wave'), findsNothing);
  });

  testWidgets('closing the payment sheet cancels the attempt', (tester) async {
    await pump(tester, _unpaid, payNow: true);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    verify(() => repo.simulatePayment('GC123', 'cancel')).called(1);
  });

  testWidgets('cash orders never start a payment, even coming from checkout', (tester) async {
    await pump(
      tester,
      const Order(id: 'o1', orderNumber: 'CMD-2026-0051', status: OrderStatus.pending, paymentMethod: 'cash'),
      payNow: true,
    );
    verifyNever(() => repo.startPayment(any(), operator: any(named: 'operator')));
    expect(find.text('Payer avec Wave'), findsNothing);
  });

  testWidgets('without payNow, the page waits for the « Payer » button', (tester) async {
    await pump(tester, _unpaid);
    verifyNever(() => repo.startPayment(any(), operator: any(named: 'operator')));
    await tester.tap(find.text('Payer 24 000 FCFA'));
    await tester.pumpAndSettle();
    expect(find.text('Payer avec Wave'), findsOneWidget);
  });

  testWidgets('ordered items are shown as a grid with quantity and price', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    repo = MockOrdersRepository();
    when(() => repo.get('o1')).thenAnswer(
      (_) async => const Order(
        id: 'o1',
        orderNumber: 'CMD-2026-0052',
        status: OrderStatus.delivered,
        paymentMethod: 'cash',
        paymentStatus: OrderPaymentStatus.paid,
        totalTtc: 39000,
        lines: [
          OrderLine(
            id: 'a',
            itemId: 'p1',
            reference: 'BP-1',
            designation: 'Plaquettes avant',
            quantity: 2,
            lineTotal: 24000,
          ),
          OrderLine(
            id: 'b',
            reference: 'FH-1',
            designation: 'Filtre à huile moteur longue durée',
            quantity: 1,
            lineTotal: 15000,
          ),
        ],
      ),
    );
    await sl.reset();
    sl.registerSingleton<OrdersRepository>(repo);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: const MaterialApp(home: OrderDetailPage(orderId: 'o1')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Articles commandés (2)'), findsOneWidget);
    expect(find.byType(OrderItemTile), findsNWidgets(2));
    expect(find.text('× 2'), findsOneWidget);
    expect(find.text('24 000 FCFA'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Articles (3)'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Articles (3)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
