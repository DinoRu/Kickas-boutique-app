import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/error/app_exception.dart';
import '../../../cart/domain/entities/checkout.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/account_repository.dart';

class CollectionState<T> extends Equatable {
  const CollectionState({this.status = LoadStatus.initial, this.items = const [], this.busyId, this.error});

  final LoadStatus status;
  final List<T> items;

  /// Élément en cours de mise à jour (par défaut, suppression).
  final String? busyId;
  final String? error;

  CollectionState<T> copyWith({LoadStatus? status, List<T>? items, String? Function()? busyId, String? error}) =>
      CollectionState<T>(
        status: status ?? this.status,
        items: items ?? this.items,
        busyId: busyId != null ? busyId() : this.busyId,
        error: error,
      );

  @override
  List<Object?> get props => [status, items, busyId, error];
}

/// Liste du compte (véhicules, adresses) : chaque modification renvoie la liste à jour.
abstract class CollectionCubit<T> extends Cubit<CollectionState<T>> {
  CollectionCubit() : super(CollectionState<T>());

  Future<List<T>> fetch();
  Future<List<T>> makeDefault(String id);
  Future<List<T>> remove(String id);

  Future<void> load() async {
    if (state.items.isEmpty) emit(state.copyWith(status: LoadStatus.loading));
    try {
      emit(state.copyWith(status: LoadStatus.success, items: await fetch()));
    } on AppException catch (e) {
      emit(state.copyWith(status: state.items.isEmpty ? LoadStatus.failure : LoadStatus.success, error: e.message));
    }
  }

  /// Après un ajout ou une modification faits dans le formulaire.
  void replace(List<T> items) => emit(state.copyWith(status: LoadStatus.success, items: items));

  Future<void> setDefault(String id) => _mutate(id, () => makeDefault(id));

  Future<void> delete(String id) => _mutate(id, () => remove(id));

  Future<void> _mutate(String id, Future<List<T>> Function() action) async {
    if (state.busyId != null) return;
    emit(state.copyWith(busyId: () => id));
    try {
      emit(state.copyWith(items: await action(), busyId: () => null));
    } on AppException catch (e) {
      emit(state.copyWith(busyId: () => null, error: e.message));
    }
  }
}

class GarageCubit extends CollectionCubit<Vehicle> {
  GarageCubit(this._repository);

  final AccountRepository _repository;

  @override
  Future<List<Vehicle>> fetch() => _repository.vehicles();
  @override
  Future<List<Vehicle>> makeDefault(String id) => _repository.setDefaultVehicle(id);
  @override
  Future<List<Vehicle>> remove(String id) => _repository.deleteVehicle(id);
}

class AddressBookCubit extends CollectionCubit<DeliveryAddress> {
  AddressBookCubit(this._repository);

  final AccountRepository _repository;

  @override
  Future<List<DeliveryAddress>> fetch() => _repository.addresses();
  @override
  Future<List<DeliveryAddress>> makeDefault(String id) => _repository.setDefaultAddress(id);
  @override
  Future<List<DeliveryAddress>> remove(String id) => _repository.deleteAddress(id);
}
