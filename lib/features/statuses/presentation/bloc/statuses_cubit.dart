import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/shop_status.dart';
import '../../domain/repositories/statuses_repository.dart';

class StatusesState extends Equatable {
  const StatusesState({this.items = const [], this.loaded = false, this.failed = false});

  final List<ShopStatus> items;

  /// Au moins un chargement réussi.
  final bool loaded;
  final bool failed;

  @override
  List<Object?> get props => [items, loaded, failed];
}

/// Statuts en ligne (global) : les bulles de l'accueil et le lecteur partagent le même état,
/// l'anneau d'une bulle s'éteint donc dès que son statut a été vu.
class StatusesCubit extends Cubit<StatusesState> {
  StatusesCubit(this._repository) : super(const StatusesState());

  final StatusesRepository _repository;

  Future<void> load() async {
    try {
      final items = await _repository.active();
      if (!isClosed) emit(StatusesState(items: items, loaded: true));
    } on AppException {
      // Les bulles sont un plus : l'accueil s'affiche sans elles.
      if (!isClosed) emit(StatusesState(items: state.items, loaded: state.loaded, failed: true));
    }
  }

  void viewed(ShopStatus status) {
    if (state.items.any((s) => s.id == status.id && !s.seen)) {
      emit(
        StatusesState(items: [for (final s in state.items) s.id == status.id ? s.markSeen() : s], loaded: state.loaded),
      );
      record(status, StatusEvent.view);
    }
  }

  Future<void> record(ShopStatus status, StatusEvent event) async {
    try {
      await _repository.record(status.id, event);
    } on AppException {
      // Mesure d'audience : sans effet pour le client.
    }
  }

  void reset() => emit(const StatusesState());
}
