import 'dart:async';

/// Signal « session expirée » émis par l'intercepteur, écouté par l'AuthBloc.
/// Découple la couche réseau de la couche présentation.
class SessionEvents {
  final _expired = StreamController<void>.broadcast();

  Stream<void> get expired => _expired.stream;

  void notifyExpired() => _expired.add(null);

  Future<void> dispose() => _expired.close();
}
