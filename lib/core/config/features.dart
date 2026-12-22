/// Fonctions prêtes mais pas encore ouvertes aux clients.
abstract final class Features {
  /// Recherche par VIN (saisie, scan, table VIN Kickas) : reportée à une version ultérieure.
  /// Le code, l'écran et le serveur restent en place ; passer à `true` pour la rouvrir.
  static const vinSearch = false;
}
