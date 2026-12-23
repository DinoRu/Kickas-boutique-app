import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/features/cart/data/models/cart_mappers.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/catalogue/presentation/product/widgets/detail_sections.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/mocks.dart';

void main() {
  const out = Product(id: 'p1', reference: 'R1', designation: 'Alternateur', priceTtc: 212400, orderable: true);
  const noPrice = Product(id: 'p2', reference: 'R2', designation: 'Démarreur');
  const inStock = Product(id: 'p3', reference: 'R3', designation: 'Filtre', stockQuantity: 4, orderable: true);

  test('an out of stock part with a price can be pre-ordered', () {
    expect(out.preorder, isTrue);
    expect(out.stockLabel, 'Pré-commande');
    expect(inStock.preorder, isFalse);
    expect(inStock.stockLabel, 'En stock');
    expect(noPrice.preorder, isFalse);
    expect(noPrice.stockLabel, 'Indisponible');
  });

  test('cart lines read the pre-ordered quantity', () {
    final line = CartMappers.line({
      'item_id': 'p1',
      'reference': 'R1',
      'designation': 'Alternateur',
      'quantity': 3,
      'stock_quantity': 1,
      'backorder_quantity': 2,
    });
    expect(line.backorderQuantity, 2);
  });

  testWidgets('the pre-order notice gives the delay and opens the urgent chat', (tester) async {
    var urgent = 0;
    await tester.pumpWidget(
      withWatch(
        MaterialApp(
          home: Scaffold(
            body: PreorderNotice(
              product: const Product(
                id: 'p1',
                reference: 'R1',
                designation: 'Alternateur',
                orderable: true,
                deliveryDays: 15,
              ),
              onUrgent: () => urgent++,
            ),
          ),
        ),
      ),
    );
    expect(find.text('En rupture : disponible en pré-commande'), findsOneWidget);
    expect(find.textContaining('livraison sous 15 jours'), findsOneWidget);
    await tester.tap(find.text('Besoin urgent ? Discuter avec l\'équipe'));
    expect(urgent, 1);
  });
}
