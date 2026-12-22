import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/config/env.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../catalogue/domain/entities/product.dart';
import '../../domain/entities/shop_video.dart';
import 'feed_player.dart';

const _shadow = [Shadow(blurRadius: 8, color: Color(0xAA000000))];

/// Une vidéo du fil : image, actions à droite, texte et pièce en bas.
class VideoSlide extends StatefulWidget {
  const VideoSlide({
    super.key,
    required this.video,
    required this.player,
    required this.muted,
    required this.onTogglePlay,
    required this.onStart,
    required this.onLike,
    required this.onSound,
    required this.onAsk,
    required this.onShare,
    required this.onProduct,
    required this.onCart,
  });

  final ShopVideo video;

  /// Nul hors de la fenêtre préparée (seule l'image fixe est montrée).
  final FeedPlayer? player;
  final bool muted;
  final VoidCallback onTogglePlay;
  final VoidCallback? onStart;
  final ValueChanged<bool> onLike;
  final VoidCallback onSound;
  final VoidCallback onAsk;
  final ValueChanged<BuildContext> onShare;
  final VoidCallback onProduct;
  final VoidCallback onCart;

  @override
  State<VideoSlide> createState() => _VideoSlideState();
}

class _VideoSlideState extends State<VideoSlide> with SingleTickerProviderStateMixin {
  late final _heart = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  Offset _heartAt = Offset.zero;
  bool _expanded = false;

  ShopVideo get video => widget.video;

  @override
  void dispose() {
    _heart.dispose();
    super.dispose();
  }

  /// Toucher deux fois aime toujours : pour retirer, on touche le cœur.
  void _doubleTap() {
    HapticFeedback.lightImpact();
    _heart.forward(from: 0);
    widget.onLike(true);
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    return Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          label: 'Vidéo : ${video.title}',
          hint: 'Toucher pour mettre en pause, deux fois pour aimer, glisser vers le haut pour la suivante',
          child: GestureDetector(
            key: Key('video-${video.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTogglePlay,
            onDoubleTapDown: (d) => _heartAt = d.localPosition,
            onDoubleTap: _doubleTap,
            child: player == null
                ? _media(null)
                : ListenableBuilder(listenable: player, builder: (_, _) => _media(player)),
          ),
        ),
        // Texte blanc lisible sur n'importe quelle image.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0xCC000000)],
                stops: [0, .15, .55, 1],
              ),
            ),
          ),
        ),
        if (player != null) ListenableBuilder(listenable: player, builder: (_, _) => _overlay(player)),
        _BigHeart(animation: _heart, at: _heartAt),
        SafeArea(
          minimum: const EdgeInsets.only(bottom: 12),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 8, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: _text()),
                      const SizedBox(width: 10),
                      _rail(),
                    ],
                  ),
                  if (video.product != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12, right: 6),
                      child: _ProductBar(
                        product: video.product!,
                        forMyVehicle: video.forMyVehicle,
                        onTap: widget.onProduct,
                        onCart: widget.onCart,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (player != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ListenableBuilder(
              listenable: player,
              builder: (_, _) => _ProgressLine(player: player),
            ),
          ),
      ],
    );
  }

  Widget _media(FeedPlayer? player) {
    final c = player != null && player.ready ? player.controller : null;
    final fit = video.isPortrait ? BoxFit.cover : BoxFit.contain;
    final poster = Env.resolveUrl(video.posterUrl)!;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Vidéo en largeur : montrée entière, sur elle-même assombrie.
        if (!video.isPortrait) Opacity(opacity: .28, child: AppNetworkImage(video.posterUrl)),
        CachedNetworkImage(
          imageUrl: poster,
          fit: fit,
          placeholder: (_, _) => const SizedBox.shrink(),
          errorWidget: (_, _, _) => const SizedBox.shrink(),
        ),
        if (c != null)
          FittedBox(
            fit: fit,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
          ),
      ],
    );
  }

  /// Au centre : chargement, pause, ou bouton pour lancer la lecture.
  Widget _overlay(FeedPlayer player) {
    if (player.waiting || player.failed) {
      final mb = video.sizeBytes / (1024 * 1024);
      final size = mb < 1
          ? '${(video.sizeBytes / 1024).ceil()} Ko'
          : '${mb.toStringAsFixed(1).replaceAll('.', ',')} Mo';
      return Center(
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xCC000000),
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 52),
          ),
          onPressed: widget.onStart,
          icon: Icon(player.failed ? Icons.refresh_rounded : Icons.play_arrow_rounded),
          label: Text(player.failed ? 'Réessayer' : 'Lire la vidéo · $size'),
        ),
      );
    }
    if (!player.playing) {
      if (!player.ready) return const SizedBox.shrink();
      return const IgnorePointer(
        child: Center(
          child: Icon(Icons.play_arrow_rounded, size: 92, color: Color(0xCCFFFFFF), shadows: _shadow),
        ),
      );
    }
    if (!player.ready) {
      return const IgnorePointer(
        child: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _text() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: video.caption == null ? null : () => setState(() => _expanded = !_expanded),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .4),
        child: SingleChildScrollView(
          physics: _expanded ? null : const NeverScrollableScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                video.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  height: 1.25,
                  fontWeight: FontWeight.w800,
                  shadows: _shadow,
                ),
              ),
              if (video.caption != null)
                Text(
                  video.caption!,
                  maxLines: _expanded ? null : 2,
                  overflow: _expanded ? null : TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.35, shadows: _shadow),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rail() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        _RailButton(
          icon: video.liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          color: video.liked ? const Color(0xFFFF4D5E) : Colors.white,
          label: video.likeCount == 0 ? 'J\'aime' : _short(video.likeCount),
          semantics: video.liked ? 'Ne plus aimer, ${video.likeCount} j\'aime' : 'Aimer, ${video.likeCount} j\'aime',
          onTap: (_) => widget.onLike(!video.liked),
        ),
        _RailButton(icon: Icons.forum_rounded, label: 'Question', onTap: (_) => widget.onAsk()),
        _RailButton(icon: Icons.share_rounded, label: 'Partager', onTap: widget.onShare),
        _RailButton(
          icon: widget.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
          label: 'Son',
          semantics: widget.muted ? 'Activer le son' : 'Couper le son',
          onTap: (_) => widget.onSound(),
        ),
      ],
    );
  }

  static String _short(int n) => n < 1000 ? '$n' : '${(n / 1000).toStringAsFixed(1).replaceAll('.', ',')} k';
}

class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.semantics,
    this.color = Colors.white,
  });

  final IconData icon;
  final String label;
  final String? semantics;
  final Color color;
  final ValueChanged<BuildContext> onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantics ?? label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: () => onTap(context),
        radius: 34,
        child: SizedBox(
          width: 62,
          child: Column(
            children: [
              SizedBox(
                height: 40,
                child: Icon(icon, size: 32, color: color, shadows: _shadow),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  shadows: _shadow,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pièce présentée : fiche au toucher, ajout au panier sans quitter la vidéo.
class _ProductBar extends StatelessWidget {
  const _ProductBar({required this.product, required this.forMyVehicle, required this.onTap, required this.onCart});

  final Product product;
  final bool forMyVehicle;
  final VoidCallback onTap;
  final VoidCallback onCart;

  @override
  Widget build(BuildContext context) {
    final cartLabel = product.inStock ? 'Ajouter' : 'Pré-commander';
    final compact = MediaQuery.textScalerOf(context).scale(14) > 18;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            spacing: 10,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox.square(dimension: 54, child: AppNetworkImage(product.thumbnailUrl)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (forMyVehicle)
                      Text(
                        'Pour votre véhicule',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.greenDark, fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    Text(
                      product.designation,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      Fmt.price(product.priceTtc),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.orangeDark, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              if (product.orderable)
                BlocSelector<CartBloc, CartState, bool>(
                  selector: (s) => s.busyItems.contains(product.id),
                  builder: (_, busy) => FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.orange,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: busy ? null : onCart,
                    // Texte très agrandi : l'icône laisse la place au nom et au prix.
                    child: compact ? Icon(Icons.add_shopping_cart_rounded, semanticLabel: cartLabel) : Text(cartLabel),
                  ),
                )
              else
                Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressLine extends StatelessWidget {
  const _ProgressLine({required this.player});

  final FeedPlayer player;

  @override
  Widget build(BuildContext context) {
    final c = player.controller;
    if (!player.ready || c == null) return const SizedBox(height: 3);
    return ValueListenableBuilder(
      valueListenable: c,
      builder: (_, v, _) => LinearProgressIndicator(
        minHeight: 3,
        value: v.duration == Duration.zero
            ? 0
            : (v.position.inMilliseconds / v.duration.inMilliseconds).clamp(0, 1).toDouble(),
        color: Colors.white,
        backgroundColor: const Color(0x40FFFFFF),
      ),
    );
  }
}

/// Grand cœur à l'endroit touché.
class _BigHeart extends StatelessWidget {
  const _BigHeart({required this.animation, required this.at});

  final Animation<double> animation;
  final Offset at;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (_, _) {
        final t = animation.value;
        if (t == 0 || t == 1) return const SizedBox.shrink();
        return Positioned(
          left: at.dx - 55,
          top: at.dy - 70 - 40 * t,
          child: IgnorePointer(
            child: Opacity(
              opacity: t < .6 ? 1 : (1 - t) / .4,
              child: Transform.scale(
                scale: Curves.elasticOut.transform((t * 1.6).clamp(0, 1)),
                child: const Icon(Icons.favorite_rounded, size: 110, color: Color(0xFFFF4D5E), shadows: _shadow),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// « Glissez vers le haut », sur la première vidéo.
class SwipeHint extends StatelessWidget {
  const SwipeHint({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0, -.1),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 5000),
          builder: (_, t, child) {
            final bounce = Curves.easeInOut.transform(((t * 4) % 1 - .5).abs() * 2);
            return Opacity(
              opacity: t < .08 ? t / .08 : (t > .85 ? (1 - t) / .15 : 1),
              child: Transform.translate(offset: Offset(0, 14 * bounce), child: child),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(28)),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Icon(Icons.keyboard_double_arrow_up_rounded, color: Colors.white),
                Text(
                  'Glissez vers le haut',
                  style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
