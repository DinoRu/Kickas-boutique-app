import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/error/app_exception.dart';
import '../../../../../shared/device/vin_photo_reader.dart';
import '../../../../../shared/widgets/brand_mark.dart';
import '../../../../account/domain/entities/account_inputs.dart';
import '../../../../account/domain/repositories/account_repository.dart';
import '../../../domain/entities/catalogue_facets.dart';
import '../../../domain/entities/product_query.dart';
import '../../../domain/entities/vin_lookup.dart';
import '../../../domain/entities/vin_text.dart';
import '../../../domain/repositories/catalogue_repository.dart';

/// Véhicule identifié par son VIN : la recherche s'ouvre sur ses pièces compatibles.
class VinMatch extends Equatable {
  const VinMatch({required this.query, required this.label, required this.saved});

  final ProductQuery query;

  /// « BYD Atto 3 2023 ».
  final String label;

  /// Enregistré (ou mis à jour) dans le garage comme véhicule par défaut.
  final bool saved;

  @override
  List<Object?> get props => [query, label, saved];
}

class VinState extends Equatable {
  const VinState({
    this.text = '',
    this.loading = false,
    this.result,
    this.year,
    this.saving = false,
    this.match,
    this.error,
    this.scanning = false,
    this.candidates = const [],
    this.fromPhoto = false,
  });

  final String text;
  final bool loading;
  final VinLookup? result;

  /// Année modèle retenue (la plus récente possible par défaut).
  final int? year;
  final bool saving;
  final VinMatch? match;
  final String? error;

  /// Photo en cours de lecture.
  final bool scanning;

  /// Plusieurs numéros lus sur la photo : le client choisit le sien.
  final List<String> candidates;

  /// Le VIN du champ vient d'une photo : le client le compare à sa carte grise.
  final bool fromPhoto;

  bool get complete => text.length == 17;

  VinState copyWith({
    String? text,
    bool? loading,
    VinLookup? Function()? result,
    int? Function()? year,
    bool? saving,
    VinMatch? match,
    String? error,
    bool? scanning,
    List<String>? candidates,
    bool? fromPhoto,
  }) => VinState(
    text: text ?? this.text,
    loading: loading ?? this.loading,
    result: result != null ? result() : this.result,
    year: year != null ? year() : this.year,
    saving: saving ?? this.saving,
    match: match,
    error: error,
    scanning: scanning ?? this.scanning,
    candidates: candidates ?? this.candidates,
    fromPhoto: fromPhoto ?? this.fromPhoto,
  );

  @override
  List<Object?> get props => [text, loading, result, year, saving, match, error, scanning, candidates, fromPhoto];
}

class VinCubit extends Cubit<VinState> {
  VinCubit(this._catalogue, this._account, this._photos) : super(const VinState());

  final CatalogueRepository _catalogue;
  final AccountRepository _account;
  final VinPhotoReader _photos;

  /// Saisie : un résultat précédent n'est plus valable dès que le VIN change.
  void setText(String raw) {
    final v = cleanVin(raw);
    if (v == state.text) return;
    emit(state.copyWith(text: v, result: () => null, year: () => null, candidates: const [], fromPhoto: false));
  }

  /// Photo de la plaque VIN ou de la carte grise ([camera]) ou photo de la galerie.
  /// Un seul VIN crédible : il remplit le champ et la recherche part. Plusieurs : le client choisit.
  Future<void> scan({required bool camera}) async {
    if (state.scanning || state.loading) return;
    try {
      final path = await _photos.pick(camera: camera);
      if (path == null) return;
      emit(state.copyWith(scanning: true, candidates: const []));
      final found = findVins(await _photos.read(path));
      if (found.isEmpty) {
        emit(
          state.copyWith(
            scanning: false,
            error:
                'Aucun VIN trouvé sur la photo. Cadrez le champ E de la carte grise ou la plaque VIN, '
                'de près, bien net et sans reflet.',
          ),
        );
        return;
      }
      final top = found.first;
      // Sûr de lui : code-barres, ou seul numéro dont le chiffre de contrôle est juste.
      final sure =
          found.length == 1 || top.fromBarcode || (top.checksumOk && found.skip(1).every((c) => !c.checksumOk));
      if (!sure) {
        emit(state.copyWith(scanning: false, candidates: [for (final c in found) c.vin]));
        return;
      }
      emit(state.copyWith(scanning: false));
      await pickCandidate(top.vin);
    } on VinPhotoException catch (e) {
      emit(state.copyWith(scanning: false, error: e.message));
    }
  }

  /// Numéro lu sur la photo, choisi par le client (ou retenu d'office) : il remplit le champ et la recherche part.
  Future<void> pickCandidate(String vin) async {
    emit(state.copyWith(text: vin, result: () => null, year: () => null, candidates: const [], fromPhoto: true));
    await lookup();
  }

  Future<void> lookup() async {
    if (state.loading) return;
    if (!state.complete) {
      emit(state.copyWith(error: 'Le VIN compte 17 caractères (il en manque ${17 - state.text.length}).'));
      return;
    }
    emit(state.copyWith(loading: true, result: () => null));
    try {
      final r = await _catalogue.lookupVin(state.text);
      emit(
        state.copyWith(
          loading: false,
          result: () => r,
          year: () => r.years.firstOrNull,
          error: r.valid ? null : (r.error ?? 'Ce VIN n\'est pas valide.'),
        ),
      );
    } on AppException catch (e) {
      emit(state.copyWith(loading: false, error: e.message));
    }
  }

  void setYear(int y) => emit(state.copyWith(year: () => y));

  /// Modèle choisi : le véhicule va dans le garage (mis à jour s'il y est déjà avec ce VIN),
  /// puis la recherche s'ouvre sur ses pièces. Un échec d'enregistrement n'empêche pas la recherche.
  Future<void> choose(FacetModel model) async {
    final r = state.result;
    if (r == null || r.brandId == null || state.saving) return;
    emit(state.copyWith(saving: true));
    final year = state.year;
    var saved = false;
    try {
      final garage = await _account.vehicles();
      final same = garage.where((v) => v.vin?.toUpperCase() == r.vin).firstOrNull;
      final input = VehicleInput(
        vehicleModelId: model.id,
        year: year,
        vin: r.vin,
        engine: same?.engine,
        plate: same?.plate,
        nickname: same?.nickname,
        isDefault: true,
      );
      same == null ? await _account.addVehicle(input) : await _account.updateVehicle(same.id, input);
      saved = true;
    } on AppException {
      saved = false;
    }
    final brand = r.brandName ?? '';
    emit(
      state.copyWith(
        saving: false,
        match: VinMatch(
          query: ProductQuery(brandId: r.brandId, vehicleModelId: model.id, year: year),
          label: [brandDisplayName(brand), model.name, if (year != null) '$year'].join(' '),
          saved: saved,
        ),
      ),
    );
  }
}
