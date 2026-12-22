/// Panier d'un visiteur sans compte, gardé sur le téléphone : pièce → quantité, dans l'ordre d'ajout.
/// Il rejoint le panier du compte à la connexion.
abstract interface class GuestCartStore {
  Future<Map<String, int>> read();
  Future<void> write(Map<String, int> lines);
}
