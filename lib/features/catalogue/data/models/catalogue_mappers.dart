import '../../../../core/network/api_client.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/vin_lookup.dart';
import '../../domain/entities/catalogue_facets.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_detail.dart';
import '../../domain/entities/product_reviews.dart';

/// Conversion JSON de l'API → entités du domaine. Seule la couche data connaît le JSON.
abstract final class CatalogueMappers {
  static Product product(Json j) => Product(
    id: j['id'] as String,
    reference: j['reference'] as String,
    designation: j['designation'] as String,
    manufacturer: j['manufacturer'] as String?,
    category: j['category'] as String?,
    brands: (j['brands'] as List?)?.cast<String>() ?? const [],
    isUniversal: j['is_universal'] as bool? ?? false,
    thumbnailUrl: j['thumbnail_url'] as String?,
    price: Fmt.parseAmount(j['price']),
    priceTtc: Fmt.parseAmount(j['price_ttc']),
    stockQuantity: j['stock_quantity'] as int? ?? 0,
    deliveryDays: j['delivery_days'] as int?,
    orderable: j['orderable'] as bool? ?? false,
    ratingAvg: Fmt.parseAmount(j['rating_avg']),
    ratingCount: j['rating_count'] as int? ?? 0,
    condition: PartCondition.parse(j['condition'] as String?),
    conditionGrade: j['condition_grade'] as String?,
    warrantyDays: j['warranty_days'] as int?,
    proPriceFromTtc: Fmt.parseAmount(j['pro_price_from_ttc']),
    priceTiers: [
      for (final t in (j['price_tiers'] as List? ?? const []).cast<Json>())
        PriceTier(
          minQty: t['min_qty'] as int,
          maxQty: t['max_qty'] as int?,
          price: Fmt.parseAmount(t['price']) ?? 0,
          priceTtc: Fmt.parseAmount(t['price_ttc']) ?? 0,
        ),
    ],
    proDiscounts: [
      for (final d in (j['pro_discounts'] as List? ?? const []).cast<Json>())
        ProDiscount(
          minQty: d['min_qty'] as int,
          maxQty: d['max_qty'] as int?,
          discountPct: Fmt.parseAmount(d['discount_pct']) ?? 0,
        ),
    ],
    proMaxDiscountPct: Fmt.parseAmount(j['pro_max_discount_pct']),
    viewerIsPro: j['viewer_is_pro'] as bool? ?? false,
    matchedReference: switch (j['matched_reference']) {
      final Json m => MatchedReference(
        brand: m['brand'] as String? ?? '',
        reference: m['reference'] as String? ?? '',
        kind: m['kind'] as String? ?? 'equivalent',
      ),
      _ => null,
    },
  );

  static ProductDetail detail(Json j) => ProductDetail(
    product: product(j),
    description: j['description'] as String?,
    conditionNotes: j['condition_notes'] as String?,
    specs: [
      for (final s in (j['specs'] as List? ?? const []).cast<Json>())
        ProductSpec(s['label'] as String, s['value'] as String),
    ],
    fitments: [
      for (final f in (j['fitments'] as List? ?? const []).cast<Json>())
        ProductFitment(
          vehicleModelId: f['vehicle_model_id'] as String,
          modelName: f['vehicle_model_name'] as String,
          brandName: f['brand_name'] as String?,
          yearFrom: f['year_from'] as int?,
          yearTo: f['year_to'] as int?,
          engine: f['engine'] as String?,
        ),
    ],
    photos: [
      for (final p in (j['photos'] as List? ?? const []).cast<Json>())
        ProductPhoto(id: p['id'] as String, url: p['url'] as String, thumbnailUrl: p['thumbnail_url'] as String?),
    ],
  );

  static CategoryCard categoryCard(Json c) => CategoryCard(
    name: c['name'] as String,
    productCount: c['product_count'] as int? ?? 0,
    imageUrl: c['image_url'] as String?,
  );

  static CatalogueFacets facets(Json j) => CatalogueFacets(
    categories: (j['categories'] as List? ?? const []).cast<String>(),
    categoryCards: [for (final c in (j['category_cards'] as List? ?? const []).cast<Json>()) categoryCard(c)],
    manufacturers: (j['manufacturers'] as List? ?? const []).cast<String>(),
    totalCount: j['total_count'] as int? ?? 0,
    universalCount: j['universal_count'] as int? ?? 0,
    brands: [
      for (final b in (j['brands'] as List? ?? const []).cast<Json>())
        FacetBrand(
          id: b['id'] as String,
          name: b['name'] as String,
          logoUrl: b['logo_url'] as String?,
          productCount: b['product_count'] as int? ?? 0,
          models: [
            for (final m in (b['models'] as List? ?? const []).cast<Json>())
              FacetModel(
                id: m['id'] as String,
                name: m['name'] as String,
                thumbnailUrl: m['thumbnail_url'] as String?,
                photoUrl: m['photo_url'] as String?,
                photoCredit: m['photo_credit'] as String?,
                productCount: m['product_count'] as int? ?? 0,
              ),
          ],
        ),
    ],
  );

  static ProductReviews reviews(Json j) {
    final summary = j['summary'] as Json? ?? const {};
    final dist = summary['distribution'] as Json? ?? const {};
    return ProductReviews(
      average: (summary['average'] as num?)?.toDouble(),
      count: summary['count'] as int? ?? 0,
      distribution: {for (final e in dist.entries) int.parse(e.key): e.value as int},
      items: [
        for (final r in (j['items'] as List? ?? const []).cast<Json>())
          ProductReview(
            id: r['id'] as String,
            rating: r['rating'] as int,
            author: r['author'] as String? ?? 'Client',
            title: r['title'] as String?,
            comment: r['comment'] as String?,
            vehicle: r['vehicle'] as String?,
            verified: r['verified'] as bool? ?? false,
            adminReply: r['admin_reply'] as String?,
            createdAt: Fmt.parseDate(r['created_at'] as String?),
          ),
      ],
    );
  }

  static VinLookup vin(Json j) {
    final brand = j['brand'];
    final models = [
      for (final m in ((j['models'] as List?) ?? const []).cast<Json>())
        FacetModel(
          id: m['id'] as String,
          name: m['name'] as String,
          thumbnailUrl: m['thumbnail_url'] as String?,
          productCount: (m['product_count'] as num?)?.toInt() ?? 0,
        ),
    ]..sort((a, b) => b.productCount.compareTo(a.productCount));
    final sug = j['suggestion'];
    final suggestion = sug is Map && sug['model_id'] != null
        ? VinSuggestion(
            modelId: sug['model_id'] as String,
            confidence: sug['confidence'] as String? ?? 'learned',
            vins: (sug['vins'] as num?)?.toInt() ?? 0,
            yearMin: (sug['year_min'] as num?)?.toInt(),
            yearMax: (sug['year_max'] as num?)?.toInt(),
          )
        : null;
    // Le modèle reconnu en tête de la grille aussi.
    if (suggestion != null) {
      final i = models.indexWhere((m) => m.id == suggestion.modelId);
      if (i > 0) models.insert(0, models.removeAt(i));
    }
    return VinLookup(
      vin: j['vin'] as String? ?? '',
      valid: j['valid'] == true,
      error: j['error'] as String?,
      wmi: j['wmi'] as String?,
      manufacturer: j['manufacturer'] as String?,
      country: j['country'] as String?,
      years: [for (final y in (j['years'] as List?) ?? const []) (y as num).toInt()],
      brandId: brand is Map ? brand['id'] as String? : null,
      brandName: brand is Map ? brand['name'] as String? : (j['brand_name'] as String?),
      models: models,
      suggestion: suggestion,
    );
  }
}
