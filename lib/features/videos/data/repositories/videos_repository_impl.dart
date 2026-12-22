import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../catalogue/data/models/catalogue_mappers.dart';
import '../../domain/entities/shop_video.dart';
import '../../domain/repositories/videos_repository.dart';
import '../datasources/videos_remote_data_source.dart';

class VideosRepositoryImpl implements VideosRepository {
  VideosRepositoryImpl(this._remote, this._tokens);

  final VideosRemoteDataSource _remote;
  final TokenStorage _tokens;

  static ShopVideo map(Json j) => ShopVideo(
    id: j['id'] as String,
    title: j['title'] as String? ?? '',
    caption: j['caption'] as String?,
    mediaUrl: j['media_url'] as String,
    posterUrl: j['poster_url'] as String,
    thumbnailUrl: j['thumbnail_url'] as String,
    width: j['width'] as int? ?? 720,
    height: j['height'] as int? ?? 1280,
    duration: Duration(milliseconds: j['duration_ms'] as int? ?? 0),
    sizeBytes: j['size_bytes'] as int? ?? 0,
    product: j['product'] == null ? null : CatalogueMappers.product(j['product'] as Json),
    forMyVehicle: j['for_my_vehicle'] as bool? ?? false,
    liked: j['liked'] as bool? ?? false,
    likeCount: j['like_count'] as int? ?? 0,
  );

  @override
  Future<VideoPage> feed({String? since, int offset = 0, int limit = 8, String? first}) async {
    final j = await _remote.feed({'offset': offset, 'limit': limit, 'since': ?since, 'first': ?first});
    return VideoPage(
      items: [for (final v in (j['items'] as List).cast<Json>()) map(v)],
      since: j['since'] as String,
      nextOffset: j['next_offset'] as int?,
    );
  }

  @override
  Future<void> record(String videoId, VideoEvent event) async {
    // Audience mesurée par client : rien à envoyer pour un visiteur sans compte.
    if (await _tokens.read() != null) await _remote.record(videoId, event.name);
  }

  @override
  Future<int> like(String videoId, {required bool liked}) async =>
      (await _remote.like(videoId, liked))['like_count'] as int? ?? 0;
}
