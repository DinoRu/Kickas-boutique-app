import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../../core/utils/formatters.dart';
import '../../../catalogue/data/models/catalogue_mappers.dart';
import '../../domain/entities/shop_status.dart';
import '../../domain/repositories/statuses_repository.dart';
import '../datasources/statuses_remote_data_source.dart';

class StatusesRepositoryImpl implements StatusesRepository {
  StatusesRepositoryImpl(this._remote, this._tokens);

  final StatusesRemoteDataSource _remote;
  final TokenStorage _tokens;

  static ShopStatus map(Json j) => ShopStatus(
    id: j['id'] as String,
    title: j['title'] as String? ?? '',
    caption: j['caption'] as String?,
    isVideo: j['media_type'] == 'video',
    mediaUrl: j['media_url'] as String,
    posterUrl: j['poster_url'] as String,
    thumbnailUrl: j['thumbnail_url'] as String,
    duration: j['duration_ms'] == null ? null : Duration(milliseconds: j['duration_ms'] as int),
    sizeBytes: j['size_bytes'] as int? ?? 0,
    action: StatusAction.parse(j['action'] as String?),
    product: j['product'] == null ? null : CatalogueMappers.product(j['product'] as Json),
    startsAt: Fmt.parseDate(j['starts_at'] as String?),
    endsAt: Fmt.parseDate(j['ends_at'] as String?),
    seen: j['seen'] as bool? ?? false,
  );

  @override
  Future<List<ShopStatus>> active() async => [for (final j in (await _remote.active()).cast<Json>()) map(j)];

  @override
  Future<void> record(String statusId, StatusEvent event) async {
    // Audience mesurée par client : rien à envoyer pour un visiteur sans compte.
    if (await _tokens.read() != null) await _remote.record(statusId, event.name);
  }
}
