import '../entities/catalogue_facets.dart';

const _accents = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'î': 'i', 'ï': 'i', 'í': 'i', 'ô': 'o', 'ö': 'o', 'ó': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ú': 'u', 'ÿ': 'y',
};

/// Minuscules, sans accents ni ponctuation, espaces simples : « Filtre à HUILE » → « filtre a huile ».
String normalizeSearch(String text) {
  final b = StringBuffer();
  for (final ch in text.toLowerCase().split('')) {
    b.write(_accents[ch] ?? (RegExp(r'[a-z0-9]').hasMatch(ch) ? ch : ' '));
  }
  return b.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// Le texte contient-il [needle] en mots entiers (« tiggo 2 » dans « plaquette tiggo 2 avant ») ?
bool _containsWords(String hay, String needle) => needle.isNotEmpty && ' $hay '.contains(' $needle ');

/// Véhicule reconnu dans une saisie libre : « plaquette corolla » → Toyota Corolla + « plaquette ».
class VehicleInText {
  const VehicleInText({required this.brand, this.model, required this.rest});

  final FacetBrand brand;
  final FacetModel? model;

  /// La saisie sans la marque ni le modèle (ce que l'on cherche pour ce véhicule).
  final String rest;
}

/// Cherche une marque et/ou un modèle du référentiel dans la saisie (le plus long nom l'emporte).
VehicleInText? findVehicleInText(String text, CatalogueFacets facets) {
  final t = normalizeSearch(text);
  if (t.isEmpty) return null;
  FacetBrand? brand;
  FacetModel? model;
  var modelName = '';
  for (final b in facets.brands) {
    for (final m in b.models) {
      final n = normalizeSearch(m.name);
      // Un nom de modèle d'un seul caractère (« 3 », « X ») serait reconnu partout.
      if (n.length < 2 || n.length <= modelName.length) continue;
      if (_containsWords(t, n)) {
        brand = b;
        model = m;
        modelName = n;
      }
    }
  }
  var brandName = '';
  if (brand == null) {
    for (final b in facets.brands) {
      final n = normalizeSearch(b.name);
      if (n.length > brandName.length && _containsWords(t, n)) {
        brand = b;
        brandName = n;
      }
    }
  } else {
    final n = normalizeSearch(brand.name);
    if (_containsWords(t, n)) brandName = n;
  }
  if (brand == null) return null;
  var rest = ' $t ';
  for (final n in [modelName, brandName]) {
    if (n.isNotEmpty) rest = rest.replaceFirst(' $n ', ' ');
  }
  // On garde les mots tels que tapés (accents compris) quand c'est possible.
  final kept = text
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => rest.contains(' ${normalizeSearch(w)} ') && normalizeSearch(w).isNotEmpty)
      .join(' ');
  return VehicleInText(brand: brand, model: model, rest: kept);
}

/// Catégories qui correspondent à la saisie (« frein » → « Freinage », « filtre » → « Filtration »).
/// Chaque mot tapé est comparé sur ses 5 premières lettres, pour tolérer pluriels et fins de mots.
List<String> matchingCategories(String text, Iterable<String> categories) {
  final words = normalizeSearch(text).split(' ').where((w) => w.length >= 3).toList();
  if (words.isEmpty) return const [];
  return categories.where((c) {
    final n = normalizeSearch(c);
    return words.every((w) => n.contains(w.length > 5 ? w.substring(0, 5) : w));
  }).toList();
}
