import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/orders/domain/entities/order.dart';
import 'package:gocab_mobile/features/orders/domain/repositories/orders_repository.dart';
import 'package:gocab_mobile/features/orders/presentation/pages/orders_page.dart';
import 'package:gocab_mobile/features/orders/presentation/widgets/order_items_grid.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

final ordersFixture = [
  Order(
    id: 'o1',
    orderNumber: 'CMD-2026-0042',
    status: OrderStatus.ready,
    isPickup: true,
    pickupPointName: 'Kickas Cocody',
    paymentMethod: 'mobile_money',
    paymentStatus: OrderPaymentStatus.paid,
    orderDate: DateTime(2026, 12, 12),
    totalTtc: 62000,
    lines: const [
      OrderLine(id: 'l1', reference: 'BP-04021', designation: 'Plaquettes de frein avant', quantity: 2),
      OrderLine(id: 'l2', reference: 'DF-4221', designation: 'Disque de frein ventilé avant', quantity: 1),
      OrderLine(id: 'l3', reference: 'LF-0091', designation: 'Liquide de frein DOT 4', quantity: 1),
    ],
  ),
  Order(
    id: 'o2',
    orderNumber: 'CMD-2026-0040',
    status: OrderStatus.pending,
    paymentMethod: 'mobile_money',
    orderDate: DateTime(2026, 12, 10),
    totalTtc: 6500,
    lines: const [OrderLine(id: 'l4', reference: 'FH-1', designation: 'Filtre à huile', quantity: 1)],
  ),
  Order(
    id: 'o3',
    orderNumber: 'CMD-2026-0031',
    status: OrderStatus.delivered,
    paymentMethod: 'cash',
    paymentStatus: OrderPaymentStatus.paid,
    orderDate: DateTime(2026, 11, 28),
    totalTtc: 38000,
    lines: const [OrderLine(id: 'l5', reference: 'AM-1', designation: 'Amortisseur avant', quantity: 1)],
  ),
];

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  late MockOrdersRepository repo;
  final opened = <String>[];

  Future<void> pump(WidgetTester tester, List<Order> orders) async {
    repo = MockOrdersRepository();
    when(
      () => repo.list(
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer((_) async => Paged(items: orders, total: orders.length, page: 1, pages: 1));
    await sl.reset();
    sl.registerSingleton<OrdersRepository>(repo);
    opened.clear();
    final router = GoRouter(
      initialLocation: '/c',
      routes: [
        GoRoute(path: '/c', builder: (_, _) => const OrdersPage()),
        GoRoute(
          path: '/boutique/commandes/:id',
          builder: (_, s) {
            opened.add(s.pathParameters['id']!);
            return const Text('détail');
          },
        ),
        GoRoute(path: '/boutique/catalogue', builder: (_, _) => const Text('catalogue')),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  testWidgets('each order shows its status, items, total and next step', (tester) async {
    await pump(tester, ordersFixture);
    expect(find.text('CMD-2026-0042'), findsOneWidget);
    expect(find.text('Prête au retrait'), findsOneWidget);
    expect(find.text('2 × Plaquettes de frein avant'), findsOneWidget);
    expect(find.text('+ 2 autres pièces'), findsOneWidget);
    // Miniatures des articles, avec la quantité.
    expect(find.byType(OrderThumbStrip), findsWidgets);
    expect(find.text('×2'), findsOneWidget);
    expect(find.text('Retrait · Kickas Cocody'), findsOneWidget);
    expect(find.text('Prête : présentez votre QR code au comptoir'), findsOneWidget);
    expect(find.text('Paiement à finaliser'), findsOneWidget);

    await tester.tap(find.text('CMD-2026-0040'));
    await tester.pumpAndSettle();
    expect(opened, ['o2']);
  });

  testWidgets('filters split orders in progress from finished ones', (tester) async {
    await pump(tester, ordersFixture);
    expect(find.text('Toutes  3'), findsOneWidget);
    await tester.tap(find.text('En cours  2'));
    await tester.pumpAndSettle();
    expect(find.text('CMD-2026-0031'), findsNothing);
    expect(find.text('CMD-2026-0042'), findsOneWidget);
    await tester.tap(find.text('Terminées  1'));
    await tester.pumpAndSettle();
    expect(find.text('CMD-2026-0031'), findsOneWidget);
    expect(find.text('CMD-2026-0042'), findsNothing);
  });

  testWidgets('no orders yet: invites to browse the catalogue', (tester) async {
    await pump(tester, const []);
    expect(find.text('Aucune commande pour le moment'), findsOneWidget);
    await tester.tap(find.text('Parcourir le catalogue'));
    await tester.pumpAndSettle();
    expect(find.text('catalogue'), findsOneWidget);
  });

  testWidgets('no layout overflow on a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, ordersFixture);
    expect(tester.takeException(), isNull);
  });
}
