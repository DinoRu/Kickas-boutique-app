import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../config/env.dart';

/// Notifications push du téléphone, vues par l'application.
abstract interface class PushMessaging {
  /// Faux sans projet Firebase configuré : l'application marche, sans push.
  Future<bool> start();

  /// Le client a-t-il déjà accepté ? Ne demande rien.
  Future<bool> allowed();

  /// Demande l'autorisation (une seule fois : le téléphone retient la réponse).
  Future<bool> ask();
  Future<String?> token();
  Stream<String> get tokenChanges;

  /// Notification reçue, application ouverte.
  Stream<void> get received;

  /// Écran à ouvrir quand le client touche une notification.
  Stream<String?> get opened;

  /// Notification touchée qui a lancé l'application.
  Future<String?> initialRoute();
}

class FirebasePushMessaging implements PushMessaging {
  FirebaseMessaging get _fcm => FirebaseMessaging.instance;
  Future<bool>? _started;

  @override
  Future<bool> start() => _started ??= _start();

  Future<bool> _start() async {
    final appId = defaultTargetPlatform == TargetPlatform.iOS ? Env.firebaseIosAppId : Env.firebaseAndroidAppId;
    final apiKey = defaultTargetPlatform == TargetPlatform.iOS ? Env.firebaseIosApiKey : Env.firebaseAndroidApiKey;
    if (appId.isEmpty || apiKey.isEmpty) return false;
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: apiKey,
          appId: appId,
          messagingSenderId: Env.firebaseSenderId,
          projectId: Env.firebaseProjectId,
          iosBundleId: 'ci.kickas.app',
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Push indisponibles : $e');
      return false;
    }
  }

  static bool _ok(NotificationSettings s) =>
      s.authorizationStatus == AuthorizationStatus.authorized ||
      s.authorizationStatus == AuthorizationStatus.provisional;

  @override
  Future<bool> allowed() async => _ok(await _fcm.getNotificationSettings());

  @override
  Future<bool> ask() async => _ok(await _fcm.requestPermission());

  @override
  Future<String?> token() async {
    // iOS : sans jeton APNs (simulateur, premier lancement), Firebase lèverait une erreur.
    if (defaultTargetPlatform == TargetPlatform.iOS && await _fcm.getAPNSToken() == null) return null;
    // L'enregistrement par identifiant (`register`) est désactivé par défaut ; notre serveur envoie par jeton.
    // ignore: deprecated_member_use
    return _fcm.getToken();
  }

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokenChanges => _fcm.onTokenRefresh;

  @override
  Stream<void> get received => FirebaseMessaging.onMessage;

  static String? _route(RemoteMessage? m) => m?.data['route'] as String?;

  @override
  Stream<String?> get opened => FirebaseMessaging.onMessageOpenedApp.map(_route);

  @override
  Future<String?> initialRoute() async => _route(await _fcm.getInitialMessage());
}
