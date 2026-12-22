import 'dart:math' as math;

import 'package:equatable/equatable.dart';

enum LocationSource { address, gps, manual }

/// Lieu de livraison affiché en haut de l'accueil (« Livrer à Cocody, Abidjan »).
class DeliveryLocation extends Equatable {
  const DeliveryLocation({required this.area, required this.city, required this.source, this.addressId});

  /// Commune ou quartier.
  final String area;
  final String city;
  final LocationSource source;

  /// Adresse du compte choisie (source = address).
  final String? addressId;

  String get label => area.isEmpty || area == city ? city : '$area, $city';

  /// Livraison express possible (Grand Abidjan).
  bool get isAbidjan => city.toLowerCase() == 'abidjan';

  Map<String, String> toJson() => {'area': area, 'city': city, 'source': source.name, 'address_id': ?addressId};

  static DeliveryLocation? fromJson(Map<String, dynamic>? j) {
    if (j == null || j['city'] == null) return null;
    return DeliveryLocation(
      area: j['area'] as String? ?? '',
      city: j['city'] as String,
      source: LocationSource.values.asNameMap()[j['source']] ?? LocationSource.manual,
      addressId: j['address_id'] as String?,
    );
  }

  @override
  List<Object?> get props => [area, city, source, addressId];
}

class Commune {
  const Commune(this.name, this.lat, this.lng);

  final String name;
  final double lat;
  final double lng;
}

/// Communes du Grand Abidjan (centres approximatifs) : choix manuel et position GPS
/// sans service de géocodage externe.
const abidjanCommunes = [
  Commune('Abobo', 5.4167, -4.0167),
  Commune('Adjamé', 5.3667, -4.0200),
  Commune('Anyama', 5.4944, -4.0517),
  Commune('Attécoubé', 5.3361, -4.0442),
  Commune('Bingerville', 5.3556, -3.8853),
  Commune('Cocody', 5.3600, -3.9800),
  Commune('Koumassi', 5.2944, -3.9500),
  Commune('Marcory', 5.3000, -3.9833),
  Commune('Plateau', 5.3236, -4.0236),
  Commune('Port-Bouët', 5.2556, -3.9264),
  Commune('Songon', 5.3197, -4.2547),
  Commune('Treichville', 5.2917, -4.0083),
  Commune('Yopougon', 5.3450, -4.0870),
];

/// Commune la plus proche, ou null au-delà de [maxKm] (hors du Grand Abidjan).
Commune? nearestCommune(double lat, double lng, {double maxKm = 25}) {
  Commune? best;
  var bestKm = double.infinity;
  for (final c in abidjanCommunes) {
    final km = _haversineKm(lat, lng, c.lat, c.lng);
    if (km < bestKm) {
      bestKm = km;
      best = c;
    }
  }
  return bestKm <= maxKm ? best : null;
}

double _haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(a));
}
