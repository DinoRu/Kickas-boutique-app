import 'package:equatable/equatable.dart';

import '../../../catalogue/domain/entities/product.dart';

/// Ce que fait le bouton du statut.
enum StatusAction {
  none,
  product,
  cart,
  chat;

  static StatusAction parse(String? v) => values.firstWhere((a) => a.name == v, orElse: () => none);
}

/// Mesures d'audience envoyées à l'API.
enum StatusEvent { view, click, share }

/// Statut de la boutique : photo ou courte vidéo, visible jusqu'à [endsAt].
class ShopStatus extends Equatable {
  const ShopStatus({
    required this.id,
    required this.title,
    required this.mediaUrl,
    required this.posterUrl,
    required this.thumbnailUrl,
    this.caption,
    this.isVideo = false,
    this.duration,
    this.sizeBytes = 0,
    this.action = StatusAction.none,
    this.product,
    this.startsAt,
    this.endsAt,
    this.seen = false,
  });

  final String id;
  final String title;
  final String? caption;
  final bool isVideo;
  final String mediaUrl;

  /// Image fixe pleine taille (la photo elle-même, ou une image de la vidéo).
  final String posterUrl;
  final String thumbnailUrl;
  final Duration? duration;
  final int sizeBytes;
  final StatusAction action;
  final Product? product;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final bool seen;

  bool isExpired([DateTime? now]) => endsAt != null && !endsAt!.isAfter(now ?? DateTime.now());

  ShopStatus markSeen() => ShopStatus(
    id: id,
    title: title,
    caption: caption,
    isVideo: isVideo,
    mediaUrl: mediaUrl,
    posterUrl: posterUrl,
    thumbnailUrl: thumbnailUrl,
    duration: duration,
    sizeBytes: sizeBytes,
    action: action,
    product: product,
    startsAt: startsAt,
    endsAt: endsAt,
    seen: true,
  );

  @override
  List<Object?> get props => [id, title, caption, mediaUrl, action, product, endsAt, seen];
}
