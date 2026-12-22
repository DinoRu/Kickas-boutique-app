import 'dart:async';

import '../features/messaging/presentation/bloc/unread_cubit.dart';
import '../features/notifications/domain/entities/app_notification.dart';
import '../features/notifications/domain/repositories/notifications_repository.dart';
import '../features/notifications/presentation/bloc/notification_badge_cubit.dart';

/// Mises à jour en direct, application ouverte : pastille Messages, cloche, et bandeau
/// quand une nouvelle notification arrive (réponse d'Allô Kickas, commande prête…).
///
/// Les push (Firebase) prennent le relais application fermée ; ici on interroge le serveur
/// à intervalle court, uniquement au premier plan et connecté.
class LiveUpdates {
  LiveUpdates({
    required this.unread,
    required this.notifications,
    required this.repository,
    required this.onNotification,
    this.isReadingMessages,
    this.every = const Duration(seconds: 20),
  });

  final UnreadCubit unread;
  final NotificationBadgeCubit notifications;
  final NotificationsRepository repository;

  /// Nouvelle notification depuis le dernier relevé (pas au démarrage).
  final void Function(AppNotification notification) onNotification;

  /// Discussion ouverte : elle se met à jour seule, on ne remet pas la pastille.
  final bool Function()? isReadingMessages;
  final Duration every;

  Timer? _timer;
  bool _primed = false;
  bool _busy = false;

  bool get running => _timer != null;

  /// Connexion ou retour au premier plan : relevé immédiat (sans bandeau), puis régulier.
  void start() {
    _timer?.cancel();
    _primed = false;
    tick();
    _timer = Timer.periodic(every, (_) => tick());
  }

  /// Arrière-plan ou déconnexion.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> tick() async {
    if (_busy) return;
    _busy = true;
    try {
      final before = notifications.state;
      await Future.wait([if (!(isReadingMessages?.call() ?? false)) unread.refresh(), notifications.refresh()]);
      if (_primed && notifications.state > before) {
        final latest = await repository.list(limit: 1);
        final n = latest.items.firstOrNull;
        if (n != null && n.readAt == null) onNotification(n);
      }
      _primed = true;
    } catch (_) {
      // Réseau indisponible : on réessaie au prochain relevé.
    } finally {
      _busy = false;
    }
  }
}
