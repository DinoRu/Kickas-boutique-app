import '../entities/shop_video.dart';

abstract interface class VideosRepository {
  /// Page du fil : non vues d'abord. [first] : vidéo à montrer en tête (lien partagé, accueil).
  Future<VideoPage> feed({String? since, int offset = 0, int limit = 8, String? first});

  Future<void> record(String videoId, VideoEvent event);

  /// Nombre de j'aime après le changement.
  Future<int> like(String videoId, {required bool liked});
}
