/// Recherche d'un VIN dans le texte lu sur une photo (plaque, pare-brise, carte grise, étiquette de portière).
///
/// La lecture n'est jamais parfaite : le VIN peut être coupé en plusieurs morceaux, collé à l'étiquette
/// du champ (« E VF1… », « VIN: … ») ou contenir O/I/Q à la place de 0/1/0, lettres qui n'existent pas
/// dans un VIN. Chaque numéro possible reçoit une note ; les meilleurs sont proposés d'abord.
library;

/// Texte (lignes) et codes-barres lus sur une photo par le téléphone.
class PhotoText {
  const PhotoText({this.lines = const [], this.barcodes = const []});

  final List<String> lines;
  final List<String> barcodes;
}

/// Numéro qui ressemble à un VIN, avec ce qui le rend crédible.
class VinCandidate {
  const VinCandidate(this.vin, {required this.score, required this.checksumOk, required this.fromBarcode});

  final String vin;
  final int score;

  /// Chiffre de contrôle (9e caractère) juste : obligatoire en Amérique du Nord,
  /// fréquent ailleurs. Un VIN juste ici a très peu de chances d'être mal lu.
  final bool checksumOk;
  final bool fromBarcode;

  @override
  String toString() => '$vin ($score)';
}

final _vinChars = RegExp(r'^[A-HJ-NPR-Z0-9]{17}$');
final _label = RegExp(r'\b(VIN|V\.?I\.?N|CHASSIS|CHÂSSIS|SERIE|SÉRIE|N° ?DE ?SERIE)\b');
// Ligne du champ E de la carte grise : « E VF1… », « E. VF1… », « E: VF1… ».
final _fieldE = RegExp(r'^\s*E\s*[.:)]?\s+');

/// VIN possibles, les plus crédibles d'abord (3 au plus).
List<VinCandidate> findVins(PhotoText photo) {
  final best = <String, VinCandidate>{};
  void add(String raw, {required int bonus, required bool barcode}) {
    final vin = _normalize(raw);
    if (vin == null) return;
    final ok = vinChecksumOk(vin);
    var score = bonus;
    if (barcode) score += 6;
    if (ok) score += 4;
    // Les 4 derniers caractères (n° de série) sont des chiffres chez presque tous les constructeurs.
    if (RegExp(r'\d{4}$').hasMatch(vin)) score += 2;
    // 10e caractère : code de l'année modèle (jamais 0, U ni Z).
    if (!'0UZ'.contains(vin[9])) score += 1;
    final prev = best[vin];
    if (prev == null || prev.score < score) {
      best[vin] = VinCandidate(vin, score: score, checksumOk: ok, fromBarcode: barcode || (prev?.fromBarcode ?? false));
    }
  }

  for (final code in photo.barcodes) {
    final c = code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (c.length == 17) add(c, bonus: 0, barcode: true);
    // Code 39 des véhicules importés : un « I » devant le VIN.
    if (c.length == 18 && c.startsWith('I')) add(c.substring(1), bonus: 0, barcode: true);
    // Données plus longues (QR) : on cherche aussi dedans.
    if (c.length > 18) _scanLine(code, (v, b) => add(v, bonus: b, barcode: true));
  }
  for (var i = 0; i < photo.lines.length; i++) {
    final line = photo.lines[i];
    final up = line.toUpperCase();
    // L'étiquette peut être sur la ligne au-dessus : « VIN » puis le numéro.
    final labelled =
        _label.hasMatch(up) || _fieldE.hasMatch(up) || (i > 0 && _label.hasMatch(photo.lines[i - 1].toUpperCase()));
    _scanLine(line, (v, b) => add(v, bonus: b + (labelled ? 2 : 0), barcode: false));
  }

  final list = best.values.toList()..sort((a, b) => b.score.compareTo(a.score));
  return list.take(3).toList();
}

/// Candidats d'une ligne : un mot de 17 caractères, des morceaux voisins qui font 17 ensemble,
/// ou un mot un peu trop long qui commence par une étiquette collée (« EVF1… », « VINVF1… »).
void _scanLine(String line, void Function(String vin, int bonus) emit) {
  final words = line
      .toUpperCase()
      .split(RegExp(r'[\s:;,/|]+'))
      .map((w) => w.replaceAll(RegExp(r'[^A-Z0-9]'), ''))
      .where((w) => w.isNotEmpty)
      .toList();
  for (var i = 0; i < words.length; i++) {
    final w = words[i];
    if (w.length == 17) emit(w, 1);
    if (w.length > 17 && w.length <= 20) {
      for (final p in const ['VIN', 'E', 'I']) {
        if (w.startsWith(p) && w.length - p.length == 17) emit(w.substring(p.length), 0);
      }
    }
    // Morceaux voisins (VIN imprimé ou lu en 2 à 4 groupes).
    var joined = w;
    for (var j = i + 1; j < words.length && j < i + 4 && joined.length < 17; j++) {
      joined += words[j];
      if (joined.length == 17) emit(joined, 0);
    }
  }
}

/// Majuscules, O/Q→0 et I→1 (lettres absentes des VIN) ; null si ce n'est pas un VIN plausible.
String? _normalize(String raw) {
  final v = raw.toUpperCase().replaceAll('O', '0').replaceAll('Q', '0').replaceAll('I', '1');
  if (!_vinChars.hasMatch(v)) return null;
  final digits = v.replaceAll(RegExp(r'[^0-9]'), '').length;
  // Un VIN mêle lettres (constructeur) et chiffres (n° de série).
  if (digits < 4 || digits == 17) return null;
  // Le code constructeur (3 premiers caractères) commence presque toujours par une lettre ou 1-9.
  if (v.startsWith('0')) return null;
  return v;
}

const _weights = [8, 7, 6, 5, 4, 3, 2, 10, 0, 9, 8, 7, 6, 5, 4, 3, 2];

int _value(String c) {
  final code = c.codeUnitAt(0);
  if (code >= 48 && code <= 57) return code - 48;
  const table = {
    'A': 1, 'B': 2, 'C': 3, 'D': 4, 'E': 5, 'F': 6, 'G': 7, 'H': 8, //
    'J': 1, 'K': 2, 'L': 3, 'M': 4, 'N': 5, 'P': 7, 'R': 9, //
    'S': 2, 'T': 3, 'U': 4, 'V': 5, 'W': 6, 'X': 7, 'Y': 8, 'Z': 9,
  };
  return table[c] ?? 0;
}

/// Chiffre de contrôle (9e caractère) d'un VIN de 17 caractères.
bool vinChecksumOk(String vin) {
  if (vin.length != 17) return false;
  var sum = 0;
  for (var i = 0; i < 17; i++) {
    sum += _value(vin[i]) * _weights[i];
  }
  final r = sum % 11;
  return vin[8] == (r == 10 ? 'X' : '$r');
}
