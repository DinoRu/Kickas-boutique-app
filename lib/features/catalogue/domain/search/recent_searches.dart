/// Dernières recherches, gardées sur le téléphone (les clients cherchent souvent les mêmes pièces).
abstract interface class RecentSearches {
  Future<List<String>> read();

  /// Ajoute en tête (sans doublon, casse et accents ignorés) et renvoie la liste à jour.
  Future<List<String>> add(String text);

  Future<List<String>> remove(String text);

  Future<void> clear();
}
