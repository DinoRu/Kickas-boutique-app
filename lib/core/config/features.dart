/// Fonctions prêtes mais pas encore ouvertes aux clients.
abstract final class Features {
  /// Recherche par VIN (saisie, scan, table VIN Kickas) : reportée à une version ultérieure.
  /// Le code, l'écran et le serveur restent en place ; passer à `true` pour la rouvrir.
  static const vinSearch = false;

  /// Épingler un message ou le marquer comme important : peu utile dans une discussion unique avec Kickas.
  static const messageMarks = false;

  /// Fil de vidéos (rangée de l'accueil et plein écran) : gardé pour une version ultérieure.
  static const videos = false;

  /// Statuts (bulles en haut de l'accueil et lecteur) : gardés pour une version ultérieure.
  static const statuses = false;

  /// Code de connexion par WhatsApp : l'envoi passe par Orange, qui ne fait que des SMS.
  /// Demande un numéro WhatsApp Business et un fournisseur qui le gère (Infobip, prêt côté serveur).
  static const whatsAppCode = false;
}
