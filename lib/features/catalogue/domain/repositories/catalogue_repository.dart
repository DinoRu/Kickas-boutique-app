import '../../../../core/utils/paged.dart';
import '../entities/catalogue_facets.dart';
import '../entities/product.dart';
import '../entities/product_detail.dart';
import '../entities/product_query.dart';
import '../entities/product_reviews.dart';
import '../entities/vin_lookup.dart';

abstract interface class CatalogueRepository {
  Future<CatalogueFacets> facets({bool forceRefresh = false});
  Future<Paged<Product>> products(ProductQuery query, {int page = 1, int limit = 20});
  Future<ProductDetail> product(String id);
  Future<ProductReviews> reviews(String productId, {int limit = 5});

  /// Catégories des pièces compatibles avec un modèle, les plus fournies d'abord.
  Future<List<CategoryCard>> modelCategories(String modelId);

  /// Recherche par VIN (n° de châssis, champ « E » de la carte grise).
  Future<VinLookup> lookupVin(String vin);
}
