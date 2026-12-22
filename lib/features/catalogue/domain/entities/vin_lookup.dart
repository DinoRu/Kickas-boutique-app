import 'package:equatable/equatable.dart';

import 'catalogue_facets.dart';

/// VIN nettoyé pour la saisie : majuscules, lettres et chiffres seulement (17 au plus).
/// Le serveur corrige aussi O→0, I→1, Q→0 (lettres interdites dans un VIN).
String cleanVin(String raw) => raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

/// Modèle que Kickas reconnaît pour ce VIN, d'après sa table VIN (code constructeur + VDS).
class VinSuggestion extends Equatable {
  const VinSuggestion({required this.modelId, required this.confidence, this.vins = 0, this.yearMin, this.yearMax});

  final String modelId;

  /// `verified` : validé par l'équipe ; `exact` : ce VIN précis est déjà connu ;
  /// `learned` : d'autres véhicules au même code ont ce modèle.
  final String confidence;

  /// Véhicules (VIN différents) qui ont montré ce modèle pour ce code.
  final int vins;
  final int? yearMin;
  final int? yearMax;

  @override
  List<Object?> get props => [modelId, confidence, vins, yearMin, yearMax];
}

/// Lecture d'un VIN par le serveur (`GET /shop/vin/{vin}`) : constructeur, pays, année(s) modèle,
/// et les modèles de la marque reconnue avec leur nombre de pièces.
class VinLookup extends Equatable {
  const VinLookup({
    required this.vin,
    required this.valid,
    this.error,
    this.wmi,
    this.manufacturer,
    this.country,
    this.years = const [],
    this.brandId,
    this.brandName,
    this.models = const [],
    this.suggestion,
  });

  final String vin;
  final bool valid;
  final String? error;
  final String? wmi;
  final String? manufacturer;
  final String? country;

  /// Années modèle possibles (le code de l'année revient tous les 30 ans), la plus récente d'abord.
  final List<int> years;

  /// Marque du référentiel Kickas (null : constructeur inconnu ou marque absente du catalogue).
  final String? brandId;
  final String? brandName;

  /// Modèles de la marque, ceux qui ont le plus de pièces d'abord.
  final List<FacetModel> models;

  /// Modèle reconnu par Kickas (null : code pas encore appris ou ambigu).
  final VinSuggestion? suggestion;

  bool get brandFound => brandId != null;

  /// Le modèle reconnu, parmi ceux de la marque.
  FacetModel? get suggestedModel {
    final id = suggestion?.modelId;
    return id == null ? null : models.where((m) => m.id == id).firstOrNull;
  }

  @override
  List<Object?> get props => [vin, valid, error, brandId, years, models, suggestion];
}
