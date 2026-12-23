import '../../features/catalogue/domain/entities/product.dart';
import '../../features/catalogue/domain/entities/product_query.dart';

/// Chemins de l'application : les mêmes que le site, pour que les liens
/// partagés et les notifications (`data.route`) ouvrent le même écran.
abstract final class Routes {
  static const login = '/login';
  static const register = '/inscription';

  /// Présentation de l'application, au premier lancement.
  static const onboarding = '/bienvenue';

  static const home = '/boutique';
  static const search = '/boutique/recherche';
  static const cart = '/boutique/panier';
  static const messages = '/boutique/messages';
  static const account = '/boutique/compte';
  static const pro = '/boutique/compte/pro';
  static const accountInfo = '/boutique/compte/informations';
  static const garage = '/boutique/compte/garage';
  static const addresses = '/boutique/compte/adresses';
  static const security = '/boutique/compte/securite';
  static const deleteAccount = '/boutique/compte/supprimer';
  static const profile = '/boutique/compte/profil';
  static const settings = '/boutique/compte/parametres';
  static const orders = '/boutique/commandes';
  static const checkout = '/boutique/panier/validation';
  static const notifications = '/boutique/notifications';
  static const favorites = '/boutique/favoris';
  static const catalogue = '/boutique/catalogue';

  /// Recherche par VIN (n° de châssis) : marque, année, modèle, puis pièces compatibles.
  static const vin = '/boutique/vin';

  /// Depuis le garage : le véhicule reconnu revient à l'écran appelant.
  static const vinForGarage = '/boutique/vin?retour=1';

  /// Catalogue : modèles d'une marque, puis pièces d'un modèle.
  static String catalogueBrand(String brandId) => '$catalogue/$brandId';
  static String catalogueModel(String brandId, String modelId) => '$catalogue/$brandId/$modelId';

  static String product(String id) => '/boutique/produits/$id';

  /// Achat immédiat d'une pièce, sans passer par le panier.
  static String buyNow(String id, int quantity) => '/boutique/produits/$id/acheter?qte=$quantity';

  /// Statut (photo ou courte vidéo) en plein écran.
  static String status(String id) => '/boutique/statuts/$id';

  /// Fil de vidéos en plein écran, éventuellement à partir de l'une d'elles.
  static const videos = '/boutique/videos';
  static String video(String id) => '$videos/$id';
  static String order(String id) => '/boutique/commandes/$id';

  /// Écran d'un onglet de la barre du bas (accueil, catalogue, panier, messages, compte) : il s'ouvre
  /// en changeant d'onglet (`go`), jamais en l'empilant (`push`), sinon le routeur lève une erreur.
  static bool isTab(String location) {
    final path = Uri.parse(location).path;
    if (path == home || path == cart || path == messages || path == account) return true;
    return path == catalogue || path.startsWith('$catalogue/');
  }

  static final _guestPages = RegExp(
    '^$home('
    '/(panier|messages|compte|compte/parametres|recherche|vin)'
    '|/catalogue(/[^/]+){0,2}'
    '|/produits/[^/]+'
    '|/statuts/[^/]+'
    '|/videos(/[^/]+)?'
    r')?/?$',
  );

  /// Page visible sans compte. Messages et Compte y proposent la connexion au lieu de leur contenu.
  static bool guestAllowed(String location) => _guestPages.hasMatch(Uri.parse(location).path);

  /// Résultats de recherche pour ces critères (mêmes paramètres que le site).
  static String searchFor(ProductQuery q) {
    final p = <String, String>{
      if (q.search?.trim().isNotEmpty == true) 'q': q.search!.trim(),
      if (q.category != null) 'categorie': q.category!,
      if (q.brandId != null) 'marque': q.brandId!,
      if (q.vehicleModelId != null) 'modele': q.vehicleModelId!,
      if (q.year != null) 'annee': '${q.year}',
      if (q.condition != null) 'etat': q.condition!.apiValue,
      if (q.inStock == true) 'stock': '1',
      if (q.universal == true) 'universel': '1',
    };
    return Uri(path: search, queryParameters: p.isEmpty ? null : p).toString();
  }

  /// Inverse de [searchFor].
  static ProductQuery queryFrom(Map<String, String> p) => ProductQuery(
    search: p['q'],
    category: p['categorie'],
    brandId: p['marque'],
    vehicleModelId: p['modele'],
    year: int.tryParse(p['annee'] ?? ''),
    condition: p['etat'] == null ? null : PartCondition.parse(p['etat']),
    inStock: p['stock'] == '1' ? true : null,
    universal: p['universel'] == '1' ? true : null,
  );
}
