/// Configuration injectée à la compilation :
/// `flutter run --dart-define-from-file=env/dev.json`.
///
/// Aucune valeur secrète ici : tout ce qui est compilé dans l'application est lisible.
abstract final class Env {
  static const flavor = String.fromEnvironment('FLAVOR', defaultValue: 'dev');
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8000/api/v1');

  /// Site web public : liens partagés (`/boutique/produits/<id>` ouvre l'application si installée).
  static const siteUrl = String.fromEnvironment('SITE_URL', defaultValue: 'http://localhost:3000');

  /// Service client : appel et WhatsApp (format international, sans espaces).
  static const supportPhone = String.fromEnvironment('SUPPORT_PHONE', defaultValue: '+2250798433927');

  /// Projet Firebase des notifications push (console Firebase → Paramètres du projet).
  /// Identifiants publics de l'application ; vides, l'application marche sans push.
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const firebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const firebaseIosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const firebaseIosApiKey = String.fromEnvironment('FIREBASE_IOS_API_KEY');
  static const firebaseAndroidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static const firebaseAndroidApiKey = String.fromEnvironment('FIREBASE_ANDROID_API_KEY');

  /// Pages légales du site (exigées par l'App Store et Google Play).
  static String get privacyUrl => '$siteUrl/confidentialite';
  static String get termsUrl => '$siteUrl/conditions';

  static bool get isProd => flavor == 'prod';

  /// Origine de l'API (`http://hôte:port`), pour les URL relatives renvoyées
  /// par l'API (`/api/v1/catalogue/photos/…`).
  static String get apiOrigin {
    final uri = Uri.parse(apiBaseUrl);
    return uri.replace(path: '', query: null, fragment: null).toString();
  }

  /// Transforme une URL renvoyée par l'API en URL absolue.
  static String? resolveUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    return '$apiOrigin${url.startsWith('/') ? '' : '/'}$url';
  }
}
