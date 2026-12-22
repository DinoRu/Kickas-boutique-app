import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/vin_lookup.dart';
import 'package:gocab_mobile/features/catalogue/presentation/vin/pages/vin_search_page.dart';

void main() {
  test('why a model is recognised, in plain words', () {
    String why(String c, [int n = 1]) => suggestionReason(VinSuggestion(modelId: 'm', confidence: c, vins: n));
    expect(why('verified'), 'Modèle reconnu par Kickas');
    expect(why('exact'), 'Ce véhicule est déjà connu de Kickas');
    expect(why('learned'), 'Reconnu grâce à un véhicule au même code');
    expect(why('learned', 4), 'Reconnu grâce à 4 véhicules au même code');
  });
}
