import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../features/catalogue/domain/entities/vin_text.dart';

/// Échec lisible par le client (appareil photo refusé, photo illisible…).
class VinPhotoException implements Exception {
  const VinPhotoException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Photo du VIN (plaque, pare-brise, carte grise) lue par le téléphone, sans envoi sur Internet.
abstract interface class VinPhotoReader {
  /// Chemin de la photo prise ([camera]) ou choisie dans la galerie ; `null` si le client annule.
  Future<String?> pick({required bool camera});

  /// Texte et codes-barres lus sur la photo.
  Future<PhotoText> read(String path);
}

/// Lecture native : Vision (iOS) et ML Kit (Android), sur le téléphone, via le canal `kickas/vin_reader`.
class NativeVinPhotoReader implements VinPhotoReader {
  const NativeVinPhotoReader();

  static const _channel = MethodChannel('kickas/vin_reader');

  @override
  Future<String?> pick({required bool camera}) async {
    try {
      // Assez de détails pour des caractères de 3 mm sur une plaque, sans photo trop lourde.
      final file = await ImagePicker().pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 2400,
        imageQuality: 92,
      );
      return file?.path;
    } on PlatformException catch (e) {
      throw VinPhotoException(
        e.code.contains('access_denied')
            ? camera
                  ? 'Kickas n\'a pas accès à l\'appareil photo. Autorisez-le dans les réglages du téléphone.'
                  : 'Kickas n\'a pas accès à vos photos. Autorisez-le dans les réglages du téléphone.'
            : 'Impossible d\'ouvrir ${camera ? 'l\'appareil photo' : 'vos photos'}.',
      );
    }
  }

  @override
  Future<PhotoText> read(String path) async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>('read', {'path': path});
      List<String> strings(Object? v) => [for (final s in (v as List? ?? const [])) '$s'];
      return PhotoText(lines: strings(r?['lines']), barcodes: strings(r?['barcodes']));
    } on MissingPluginException {
      throw const VinPhotoException('La lecture de photo n\'est pas disponible ici. Saisissez le VIN.');
    } on PlatformException {
      throw const VinPhotoException('Photo illisible. Reprenez-la bien à plat, nette et sans reflet.');
    }
  }
}
