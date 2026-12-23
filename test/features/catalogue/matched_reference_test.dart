import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gocab_mobile/features/catalogue/data/models/catalogue_mappers.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/catalogue/presentation/widgets/product_card.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/mocks.dart';

Map<String, dynamic> _json([Object? match]) => {
  'id': 'p1',
  'reference': 'KCK-FG-001',
  'designation': 'Filtre à carburant',
  'manufacturer': 'Denso',
  'price_ttc': '11800',
  'stock_quantity': 3,
  'matched_reference': match,
};

Future<void> _pump(WidgetTester tester, Product p) => tester.pumpWidget(
  withWatch(
    MaterialApp.router(
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Scaffold(
              body: Center(
                child: SizedBox(width: 180, height: 300, child: ProductCard(product: p)),
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);

void main() {
  test('reads the reference that matched the search', () {
    final p = CatalogueMappers.product(_json({'brand': 'Toyota', 'reference': '23300-0D020', 'kind': 'oem'}));
    expect(p.matchedReference?.label, 'Réf. d\'origine Toyota 23300-0D020');
    final e = CatalogueMappers.product(_json({'brand': 'Bosch', 'reference': '0 450 905', 'kind': 'aftermarket'}));
    expect(e.matchedReference?.label, 'Équivalent Bosch 0 450 905');
    expect(CatalogueMappers.product(_json()).matchedReference, isNull);
  });

  testWidgets('the card says which reference matched, instead of the Kickas one', (tester) async {
    await _pump(
      tester,
      CatalogueMappers.product(_json({'brand': 'Toyota', 'reference': '23300-0D020', 'kind': 'oem'})),
    );
    expect(find.text('Réf. d\'origine Toyota 23300-0D020'), findsOneWidget);
    expect(find.text('Denso · KCK-FG-001'), findsNothing);
  });

  testWidgets('without a reference search, the card shows maker and reference', (tester) async {
    await _pump(tester, CatalogueMappers.product(_json()));
    expect(find.text('Denso · KCK-FG-001'), findsOneWidget);
  });
}
