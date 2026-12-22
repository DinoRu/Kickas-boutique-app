import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/error/app_exception.dart';
import '../../../cart/domain/entities/checkout.dart';
import '../../../orders/domain/entities/order.dart';
import '../../../orders/domain/repositories/orders_repository.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/account_repository.dart';

class AccountState extends Equatable {
  const AccountState({
    this.status = LoadStatus.initial,
    this.profile,
    this.vehicles = const [],
    this.addresses = const [],
    this.pickups = const [],
    this.avatarBusy = false,
    this.error,
  });

  final LoadStatus status;
  final Profile? profile;
  final List<Vehicle> vehicles;
  final List<DeliveryAddress> addresses;

  /// Commandes prêtes au point de retrait : leur QR code est montré en haut du compte.
  final List<Order> pickups;

  /// Photo de profil en cours d'envoi ou de suppression.
  final bool avatarBusy;

  /// Dernière erreur (chargement ou photo), affichée une fois.
  final String? error;

  Vehicle? get defaultVehicle => vehicles.where((v) => v.isDefault).firstOrNull ?? vehicles.firstOrNull;
  DeliveryAddress? get defaultAddress => addresses.where((a) => a.isDefault).firstOrNull ?? addresses.firstOrNull;

  AccountState copyWith({
    LoadStatus? status,
    Profile? profile,
    List<Vehicle>? vehicles,
    List<DeliveryAddress>? addresses,
    List<Order>? pickups,
    bool? avatarBusy,
    String? error,
  }) => AccountState(
    status: status ?? this.status,
    profile: profile ?? this.profile,
    vehicles: vehicles ?? this.vehicles,
    addresses: addresses ?? this.addresses,
    pickups: pickups ?? this.pickups,
    avatarBusy: avatarBusy ?? this.avatarBusy,
    error: error,
  );

  @override
  List<Object?> get props => [status, profile, vehicles, addresses, pickups, avatarBusy, error];
}

/// Onglet Compte : profil, résumé du garage et des adresses, photo de profil.
class AccountCubit extends Cubit<AccountState> {
  AccountCubit(this._repository, [this._orders]) : super(const AccountState());

  final AccountRepository _repository;

  /// Facultatif : sans lui, pas de QR code de retrait (pages qui n'en ont pas besoin).
  final OrdersRepository? _orders;

  /// Commandes prêtes à retirer ; une erreur ici ne bloque pas le reste du compte.
  Future<List<Order>?> _pickups() async {
    final orders = _orders;
    if (orders == null) return null;
    try {
      final page = await orders.list(limit: 20);
      return page.items.where((o) => o.status == OrderStatus.ready && o.isPickup && o.pickupCode != null).toList();
    } on AppException {
      return null;
    }
  }

  Future<void> load() async {
    if (state.profile == null) emit(const AccountState(status: LoadStatus.loading));
    try {
      final profile = _repository.profile();
      final vehicles = _repository.vehicles();
      final addresses = _repository.addresses();
      final pickups = _pickups();
      emit(
        state.copyWith(
          status: LoadStatus.success,
          profile: await profile,
          vehicles: await vehicles,
          addresses: await addresses,
          pickups: await pickups,
        ),
      );
    } on AppException catch (e) {
      emit(state.copyWith(status: state.profile == null ? LoadStatus.failure : LoadStatus.success, error: e.message));
    }
  }

  Future<void> setAvatar(String filePath) => _avatar(() => _repository.uploadAvatar(filePath));

  Future<void> removeAvatar() => _avatar(_repository.removeAvatar);

  Future<void> _avatar(Future<Profile> Function() action) async {
    if (state.avatarBusy) return;
    emit(state.copyWith(avatarBusy: true));
    try {
      emit(state.copyWith(profile: await action(), avatarBusy: false));
    } on AppException catch (e) {
      emit(state.copyWith(avatarBusy: false, error: e.message));
    }
  }
}
