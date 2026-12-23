import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/app_exception.dart';
import '../domain/watch_repository.dart';

class WatchState extends Equatable {
  const WatchState({this.favorites = const {}, this.stockAlerts = const {}});

  final Set<String> favorites;
  final Set<String> stockAlerts;

  @override
  List<Object?> get props => [favorites, stockAlerts];
}

/// Cœurs et alertes « Prévenez-moi » du client. Global : le même cœur s'allume partout dans l'application.
class WatchCubit extends Cubit<WatchState> {
  WatchCubit(this._repository) : super(const WatchState());

  final WatchRepository _repository;
  Future<void>? _loading;

  Future<void> load() => _loading = _load();

  Future<void> _load() async {
    try {
      final w = await _repository.watched();
      if (!isClosed) emit(WatchState(favorites: w.favorites, stockAlerts: w.stockAlerts));
    } catch (_) {
      // Non critique : cœurs éteints jusqu'au prochain chargement.
    }
  }

  void reset() {
    _loading = null;
    emit(const WatchState());
  }

  /// Affiché tout de suite, annulé si le serveur refuse. Renvoie le message d'erreur, ou null.
  Future<String?> setFavorite(String id, bool on) =>
      _change(on, () => _repository.setFavorite(id, on), (on) => _with(favorites: _toggled(state.favorites, id, on)));

  Future<String?> setStockAlert(String id, bool on) => _change(
    on,
    () => _repository.setStockAlert(id, on),
    (on) => _with(stockAlerts: _toggled(state.stockAlerts, id, on)),
  );

  Future<String?> _change(bool on, Future<void> Function() send, void Function(bool on) show) async {
    // Juste après la connexion, la liste arrive encore : elle effacerait ce changement.
    await _loading;
    if (isClosed) return null;
    show(on);
    try {
      await send();
      return null;
    } on AppException catch (e) {
      if (!isClosed) show(!on);
      return e.message;
    }
  }

  void _with({Set<String>? favorites, Set<String>? stockAlerts}) =>
      emit(WatchState(favorites: favorites ?? state.favorites, stockAlerts: stockAlerts ?? state.stockAlerts));

  static Set<String> _toggled(Set<String> ids, String id, bool on) => on ? {...ids, id} : ({...ids}..remove(id));
}
