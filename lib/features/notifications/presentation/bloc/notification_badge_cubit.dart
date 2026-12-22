import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/notifications_repository.dart';

/// Nombre de notifications non lues (pastille de la cloche). Global à l'application.
class NotificationBadgeCubit extends Cubit<int> {
  NotificationBadgeCubit(this._repository) : super(0);

  final NotificationsRepository _repository;

  Future<void> refresh() async {
    try {
      emit(await _repository.unreadCount());
    } catch (_) {
      // Pastille non critique : on garde la dernière valeur.
    }
  }

  void set(int value) => emit(value < 0 ? 0 : value);
  void reset() => emit(0);
}
