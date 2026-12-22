import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/messaging_repository.dart';

/// Nombre de messages non lus (pastille de l'onglet Messages).
class UnreadCubit extends Cubit<int> {
  UnreadCubit(this._repository) : super(0);

  final MessagingRepository _repository;

  Future<void> refresh() async {
    try {
      emit(await _repository.unreadCount());
    } catch (_) {
      // Pastille non critique : on garde la dernière valeur.
    }
  }

  void markAllRead() => emit(0);
  void reset() => emit(0);
}
