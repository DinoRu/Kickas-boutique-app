import '../../../../core/utils/paged.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/catalogue_facets.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_detail.dart';
import '../../domain/entities/product_query.dart';
import '../../domain/entities/product_reviews.dart';
import '../../domain/entities/vin_lookup.dart';
import '../../domain/repositories/catalogue_repository.dart';
import '../datasources/catalogue_remote_data_source.dart';
import '../models/catalogue_mappers.dart';

class CatalogueRepositoryImpl implements CatalogueRepository {
  CatalogueRepositoryImpl(this._remote);

  final CatalogueRemoteDataSource _remote;

  // Les filtres changent rarement : gardés en mémoire 10 minutes.
  CatalogueFacets? _facets;
  DateTime? _facetsAt;
  static const _facetsTtl = Duration(minutes: 10);

  @override
  Future<CatalogueFacets> facets({bool forceRefresh = false}) async {
    final fresh = _facetsAt != null && DateTime.now().difference(_facetsAt!) < _facetsTtl;
    if (!forceRefresh && fresh && _facets != null) return _facets!;
    _facets = CatalogueMappers.facets(await _remote.facets());
    _facetsAt = DateTime.now();
    return _facets!;
  }

  @override
  Future<Paged<Product>> products(ProductQuery query, {int page = 1, int limit = 20}) async {
    final json = await _remote.products({...query.toQueryParameters(), 'page': page, 'limit': limit});
    return Paged.fromJson(json, CatalogueMappers.product);
  }

  @override
  Future<ProductDetail> product(String id) async => CatalogueMappers.detail(await _remote.product(id));

  @override
  Future<ProductReviews> reviews(String productId, {int limit = 5}) async =>
      CatalogueMappers.reviews(await _remote.reviews(productId, limit));

  @override
  Future<List<CategoryCard>> modelCategories(String modelId) async => [
    for (final c in (await _remote.modelCategories(modelId)).cast<Json>()) CatalogueMappers.categoryCard(c),
  ];

  @override
  Future<VinLookup> lookupVin(String vin) async => CatalogueMappers.vin(await _remote.vin(vin));
}
