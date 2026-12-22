import 'delivery_location.dart';

/// Position de l'appareil (interface : remplaçable dans les tests).
abstract interface class PositionProvider {
  /// Lève une [AppException] lisible si la localisation est refusée ou désactivée.
  Future<({double lat, double lng})> current();
}

/// Dernier lieu choisi, gardé sur le téléphone.
abstract interface class LocationStore {
  Future<DeliveryLocation?> read();
  Future<void> write(DeliveryLocation location);
}
