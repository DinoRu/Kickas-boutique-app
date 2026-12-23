import 'dart:async';

import 'package:flutter/foundation.dart';

import '../network/api_client.dart';
import 'push_messaging.dart';

/// Relie ce téléphone au compte connecté, pour que le serveur sache où envoyer les notifications.
/// Rien ici ne doit gêner le client : une erreur laisse simplement l'application sans push.
class PushRegistrar {
  PushRegistrar(this._push, this._api);

  final PushMessaging _push;
  final ApiClient _api;
  StreamSubscription<String>? _changes;
  StreamSubscription<String?>? _opened;
  StreamSubscription<void>? _received;

  /// Notification touchée : ouvrir cet écran.
  void Function(String route)? onOpen;

  /// Notification reçue, application ouverte : la relever tout de suite.
  void Function()? onReceived;
  bool _signedIn = false;
  String? _token;

  /// Connexion ou ouverture de l'application : sans rien demander au client.
  Future<void> signedIn() async {
    _signedIn = true;
    _token = null; // peut-être un autre compte : le serveur doit rattacher le téléphone à celui-ci
    await _quietly(() async {
      if (!await _push.start()) return;
      if (_changes == null) {
        _changes = _push.tokenChanges.listen((t) => _quietly(() => _send(t)));
        _received = _push.received.listen((_) => onReceived?.call());
        _opened = _push.opened.listen(_open);
        _open(await _push.initialRoute());
      }
      if (await _push.allowed()) await _register();
    });
  }

  /// Au moment utile (favori, « Prévenez-moi », commande) : demande l'autorisation si besoin.
  Future<void> askAndRegister() => _quietly(() async {
    if (await _push.start() && await _push.ask()) await _register();
  });

  /// Avant la déconnexion, tant que la session est valable : ce téléphone ne doit plus
  /// recevoir les notifications du compte.
  Future<void> signingOut() async {
    _signedIn = false;
    final token = _token;
    _token = null;
    if (token == null) return;
    await _quietly(() => _api.delete<dynamic>('/devices', query: {'token': token}).timeout(const Duration(seconds: 4)));
  }

  void _open(String? route) {
    if (route != null && route.startsWith('/boutique')) onOpen?.call(route);
  }

  Future<void> dispose() async {
    await _changes?.cancel();
    await _received?.cancel();
    await _opened?.cancel();
    _changes = null;
  }

  Future<void> _register() async {
    final token = await _push.token();
    if (token != null) await _send(token);
  }

  Future<void> _send(String token) async {
    if (!_signedIn || token == _token) return;
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    await _api.post<dynamic>('/devices', data: {'token': token, 'platform': ios ? 'ios' : 'android'});
    _token = token;
  }

  Future<void> _quietly(Future<void> Function() run) async {
    try {
      await run();
    } catch (e) {
      debugPrint('Push : $e');
    }
  }
}
