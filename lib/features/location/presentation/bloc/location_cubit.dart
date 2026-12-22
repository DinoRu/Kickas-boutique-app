import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../../cart/domain/entities/checkout.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../domain/delivery_location.dart';
import '../../domain/location_services.dart';

class LocationState extends Equatable {
  const LocationState({
    this.location,
    this.addresses = const [],
    this.locating = false,
    this.ready = false,
    this.error,
  });

  final DeliveryLocation? location;
  final List<DeliveryAddress> addresses;
  final bool locating;

  /// Premier chargement terminé (évite d'afficher « Choisir » une fraction de seconde).
  final bool ready;
  final String? error;

  LocationState copyWith({
    DeliveryLocation? location,
    List<DeliveryAddress>? addresses,
    bool? locating,
    bool? ready,
    String? error,
  }) => LocationState(
    location: location ?? this.location,
    addresses: addresses ?? this.addresses,
    locating: locating ?? this.locating,
    ready: ready ?? this.ready,
    error: error,
  );

  @override
  List<Object?> get props => [location, addresses, locating, ready, error];
}

/// Lieu de livraison : choix enregistré, sinon adresse par défaut du compte.
class LocationCubit extends Cubit<LocationState> {
  LocationCubit(this._cart, this._store, this._position) : super(const LocationState());

  final CartRepository _cart;
  final LocationStore _store;
  final PositionProvider _position;

  /// [guest] : visiteur sans compte ; l'adresse choisie par le compte précédent ne s'affiche plus.
  Future<void> load({bool guest = false}) async {
    var saved = await _store.read();
    if (guest && saved?.source == LocationSource.address) saved = null;
    var addresses = const <DeliveryAddress>[];
    try {
      addresses = await _cart.addresses();
    } on AppException {
      // Hors ligne : on garde le choix enregistré.
    }
    if (isClosed) return;
    var location = saved;
    // Adresse supprimée depuis : on retombe sur l'adresse par défaut.
    if (location?.source == LocationSource.address &&
        addresses.isNotEmpty &&
        !addresses.any((a) => a.id == location!.addressId)) {
      location = null;
    }
    if (location == null && addresses.isNotEmpty) {
      location = _fromAddress(addresses.where((a) => a.isDefault).firstOrNull ?? addresses.first);
    }
    emit(LocationState(location: location, addresses: addresses, ready: true));
  }

  Future<void> chooseAddress(DeliveryAddress a) => _set(_fromAddress(a));

  Future<void> chooseCommune(String commune) =>
      _set(DeliveryLocation(area: commune, city: 'Abidjan', source: LocationSource.manual));

  Future<void> useDevicePosition() async {
    if (state.locating) return;
    emit(state.copyWith(locating: true));
    try {
      final p = await _position.current();
      final commune = nearestCommune(p.lat, p.lng);
      if (commune == null) {
        emit(
          state.copyWith(
            locating: false,
            error: 'Vous semblez hors d\'Abidjan : choisissez une adresse ou une commune.',
          ),
        );
        return;
      }
      await _set(DeliveryLocation(area: commune.name, city: 'Abidjan', source: LocationSource.gps));
    } on AppException catch (e) {
      emit(state.copyWith(locating: false, error: e.message));
    }
  }

  Future<void> _set(DeliveryLocation location) async {
    emit(state.copyWith(location: location, locating: false, ready: true));
    await _store.write(location);
  }

  void reset() => emit(const LocationState());

  static DeliveryLocation _fromAddress(DeliveryAddress a) =>
      DeliveryLocation(area: a.area, city: a.city, source: LocationSource.address, addressId: a.id);
}
