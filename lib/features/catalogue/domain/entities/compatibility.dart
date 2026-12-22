import 'package:equatable/equatable.dart';

import 'product_detail.dart';

enum CompatibilityStatus {
  /// La pièce est référencée pour ce véhicule (modèle et année).
  compatible,

  /// Pièce universelle (toutes marques).
  universal,

  /// Même modèle, mais l'année ne correspond pas aux années référencées.
  checkYear,

  /// Ce véhicule n'apparaît pas dans les compatibilités.
  notListed,
}

/// Résultat pour un véhicule du garage du client.
class Compatibility extends Equatable {
  const Compatibility({required this.status, required this.vehicleLabel});

  final CompatibilityStatus status;
  final String vehicleLabel;

  bool get isPositive => status == CompatibilityStatus.compatible || status == CompatibilityStatus.universal;

  @override
  List<Object?> get props => [status, vehicleLabel];
}

/// Véhicule réduit à ce qu'il faut pour vérifier la compatibilité.
class GarageVehicleRef {
  const GarageVehicleRef({required this.vehicleModelId, required this.label, this.year});

  final String? vehicleModelId;
  final String label;
  final int? year;
}

/// Règle métier pure (testable sans Flutter).
Compatibility checkCompatibility(ProductDetail detail, GarageVehicleRef vehicle) {
  if (detail.product.isUniversal) {
    return Compatibility(status: CompatibilityStatus.universal, vehicleLabel: vehicle.label);
  }
  final sameModel = detail.fitments.where((f) => f.vehicleModelId == vehicle.vehicleModelId).toList();
  if (sameModel.isEmpty) {
    return Compatibility(status: CompatibilityStatus.notListed, vehicleLabel: vehicle.label);
  }
  final y = vehicle.year;
  final yearOk =
      y == null ||
      sameModel.any((f) => (f.yearFrom == null || y >= f.yearFrom!) && (f.yearTo == null || y <= f.yearTo!));
  return Compatibility(
    status: yearOk ? CompatibilityStatus.compatible : CompatibilityStatus.checkYear,
    vehicleLabel: vehicle.label,
  );
}
