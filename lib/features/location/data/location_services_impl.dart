import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/error/app_exception.dart';
import '../domain/delivery_location.dart';
import '../domain/location_services.dart';

class GeolocatorPositionProvider implements PositionProvider {
  @override
  Future<({double lat, double lng})> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const AppException('Activez la localisation du téléphone, ou choisissez votre commune.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw const AppException('Localisation refusée : choisissez votre commune dans la liste.');
    }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 12)),
      );
      return (lat: p.latitude, lng: p.longitude);
    } catch (_) {
      throw const AppException('Position introuvable pour le moment. Choisissez votre commune.');
    }
  }
}

class PrefsLocationStore implements LocationStore {
  PrefsLocationStore([SharedPreferencesAsync? prefs]) : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;
  static const _key = 'delivery_location';

  @override
  Future<DeliveryLocation?> read() async {
    final raw = await _prefs.getString(_key);
    if (raw == null) return null;
    try {
      return DeliveryLocation.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(DeliveryLocation location) => _prefs.setString(_key, jsonEncode(location.toJson()));
}
