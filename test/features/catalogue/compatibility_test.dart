import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/compatibility.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_detail.dart';

void main() {
  const product = Product(id: 'p1', reference: 'R1', designation: 'Amortisseur');
  const detail = ProductDetail(
    product: product,
    fitments: [ProductFitment(vehicleModelId: 'corolla', modelName: 'Corolla', yearFrom: 2014, yearTo: 2019)],
  );
  GarageVehicleRef car(String? model, int? year) =>
      GarageVehicleRef(vehicleModelId: model, label: 'Toyota Corolla', year: year);

  test('same model within the years is compatible', () {
    expect(checkCompatibility(detail, car('corolla', 2018)).status, CompatibilityStatus.compatible);
  });

  test('same model without a year is considered compatible', () {
    expect(checkCompatibility(detail, car('corolla', null)).status, CompatibilityStatus.compatible);
  });

  test('same model outside the years asks to check the year', () {
    expect(checkCompatibility(detail, car('corolla', 2022)).status, CompatibilityStatus.checkYear);
  });

  test('another model is not listed', () {
    expect(checkCompatibility(detail, car('hilux', 2018)).status, CompatibilityStatus.notListed);
  });

  test('a universal part fits every vehicle', () {
    const universal = ProductDetail(
      product: Product(id: 'p2', reference: 'R2', designation: 'Ampoule', isUniversal: true),
    );
    final c = checkCompatibility(universal, car('hilux', 2018));
    expect(c.status, CompatibilityStatus.universal);
    expect(c.isPositive, isTrue);
  });
}
