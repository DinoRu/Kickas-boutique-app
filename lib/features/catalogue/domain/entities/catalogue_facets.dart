import 'package:equatable/equatable.dart';

class FacetModel extends Equatable {
  const FacetModel({
    required this.id,
    required this.name,
    this.thumbnailUrl,
    this.photoUrl,
    this.photoCredit,
    this.productCount = 0,
  });

  final String id;
  final String name;
  final String? thumbnailUrl;
  final String? photoUrl;

  /// Auteur et licence de la photo (Wikimedia Commons) : à afficher avec la photo.
  final String? photoCredit;
  final int productCount;

  @override
  List<Object?> get props => [id, name, productCount];
}

class FacetBrand extends Equatable {
  const FacetBrand({required this.id, required this.name, this.logoUrl, this.productCount = 0, this.models = const []});

  final String id;
  final String name;
  final String? logoUrl;
  final int productCount;
  final List<FacetModel> models;

  /// Modèles qui ont au moins une pièce, par ordre alphabétique.
  List<FacetModel> get stockedModels =>
      models.where((m) => m.productCount > 0).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  @override
  List<Object?> get props => [id, name, productCount, models];
}

/// Catégorie de l'accueil : nombre de pièces et photo d'une pièce de la catégorie.
class CategoryCard extends Equatable {
  const CategoryCard({required this.name, this.productCount = 0, this.imageUrl});

  final String name;
  final int productCount;
  final String? imageUrl;

  @override
  List<Object?> get props => [name, productCount, imageUrl];
}

/// Filtres disponibles dans la boutique (catégories, marques et modèles).
class CatalogueFacets extends Equatable {
  const CatalogueFacets({
    this.categories = const [],
    this.categoryCards = const [],
    this.manufacturers = const [],
    this.brands = const [],
    this.totalCount = 0,
    this.universalCount = 0,
  });

  final List<String> categories;

  /// Catégories les plus fournies d'abord (vide sur une ancienne API : voir [cards]).
  final List<CategoryCard> categoryCards;
  final List<String> manufacturers;
  final List<FacetBrand> brands;
  final int totalCount;

  /// Pièces sans véhicule associé : elles vont sur tous les véhicules.
  final int universalCount;

  FacetBrand? brand(String id) => brands.where((b) => b.id == id).firstOrNull;

  /// Marque et modèle d'un modèle du référentiel (véhicule du garage).
  (FacetBrand, FacetModel)? modelById(String id) {
    for (final b in brands) {
      for (final m in b.models) {
        if (m.id == id) return (b, m);
      }
    }
    return null;
  }

  /// Marques qui ont au moins une pièce, les plus fournies d'abord.
  List<FacetBrand> get stockedBrands =>
      brands.where((b) => b.productCount > 0).toList()..sort((a, b) => b.productCount.compareTo(a.productCount));

  /// Toutes les marques, les mieux fournies d'abord puis A→Z (rangée de l'accueil).
  List<FacetBrand> get brandsByStock => [...brands]
    ..sort((a, b) {
      final byCount = b.productCount.compareTo(a.productCount);
      return byCount != 0 ? byCount : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  /// Tuiles de l'accueil ; à défaut, les noms seuls.
  List<CategoryCard> get cards =>
      categoryCards.isNotEmpty ? categoryCards : [for (final c in categories) CategoryCard(name: c)];

  @override
  List<Object?> get props => [categories, categoryCards, manufacturers, brands, totalCount, universalCount];
}
