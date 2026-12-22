import 'package:equatable/equatable.dart';

import '../../../catalogue/domain/entities/product.dart';

/// Mesures d'audience envoyées à l'API (`complete` : regardée jusqu'au bout).
enum VideoEvent { view, complete, click, share }

/// Vidéo du fil vertical, avec la pièce qu'elle présente.
class ShopVideo extends Equatable {
  const ShopVideo({
    required this.id,
    required this.title,
    required this.mediaUrl,
    required this.posterUrl,
    required this.thumbnailUrl,
    this.caption,
    this.width = 720,
    this.height = 1280,
    this.duration = Duration.zero,
    this.sizeBytes = 0,
    this.product,
    this.forMyVehicle = false,
    this.liked = false,
    this.likeCount = 0,
  });

  final String id;
  final String title;
  final String? caption;
  final String mediaUrl;
  final String posterUrl;
  final String thumbnailUrl;
  final int width;
  final int height;
  final Duration duration;
  final int sizeBytes;
  final Product? product;

  /// La pièce va à un véhicule du garage du client.
  final bool forMyVehicle;
  final bool liked;
  final int likeCount;

  /// Filmée en hauteur : elle remplit l'écran. Sinon elle est montrée entière.
  bool get isPortrait => height / width >= 1.5;

  ShopVideo withLike({required bool liked, required int count}) => ShopVideo(
    id: id,
    title: title,
    caption: caption,
    mediaUrl: mediaUrl,
    posterUrl: posterUrl,
    thumbnailUrl: thumbnailUrl,
    width: width,
    height: height,
    duration: duration,
    sizeBytes: sizeBytes,
    product: product,
    forMyVehicle: forMyVehicle,
    liked: liked,
    likeCount: count,
  );

  @override
  List<Object?> get props => [id, title, caption, mediaUrl, product, forMyVehicle, liked, likeCount];
}

/// Page du fil. [since] fige l'ordre d'une page à l'autre ; [nextOffset] est nul à la fin.
class VideoPage extends Equatable {
  const VideoPage({required this.items, required this.since, this.nextOffset});

  final List<ShopVideo> items;
  final String since;
  final int? nextOffset;

  @override
  List<Object?> get props => [items, since, nextOffset];
}
