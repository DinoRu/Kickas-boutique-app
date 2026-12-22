import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/config/env.dart';
import '../../../../core/media/video_autoplay.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../catalogue/domain/entities/product.dart';
import '../../../catalogue/presentation/product/widgets/ask_seller_sheet.dart';
import '../../domain/entities/shop_status.dart';
import '../bloc/statuses_cubit.dart';

/// Statuts en plein écran, enchaînés à partir de [statusId].
///
/// Toucher à droite / à gauche : suivant / précédent. Appui long : pause. Glisser vers le bas : fermer.
class StatusViewerPage extends StatefulWidget {
  const StatusViewerPage({super.key, required this.statusId});

  final String statusId;

  static const photoDuration = Duration(seconds: 6);

  @override
  State<StatusViewerPage> createState() => _StatusViewerPageState();
}

class _StatusViewerPageState extends State<StatusViewerPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// Avancement du statut affiché : minuterie pour une photo, position de lecture pour une vidéo.
  late final _progress = AnimationController(vsync: this, duration: StatusViewerPage.photoDuration)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && !_current.isVideo) _next();
    });

  /// Liste figée à l'ouverture : l'ordre ne bouge pas pendant la lecture.
  List<ShopStatus>? _items;
  int _index = 0;
  VideoPlayerController? _video;
  bool _videoReady = false;
  bool _videoError = false;

  /// Vidéo non lancée d'elle-même (réglage data) : le client touche « Lire ».
  bool _waitingForTap = false;
  bool _muted = false;
  bool _closing = false;

  /// Raisons d'être en pause (appui, fenêtre ouverte, application en arrière-plan).
  final _holds = <String>{};
  double _drag = 0;

  /// Change à chaque statut : une vidéo chargée trop tard est ignorée.
  int _turn = 0;

  ShopStatus get _current => _items![_index];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Après le premier affichage : le préchargement des images a besoin du contexte complet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _open();
    });
  }

  Future<void> _open() async {
    final cubit = context.read<StatusesCubit>();
    var items = cubit.state.items;
    if (!items.any((s) => s.id == widget.statusId && !s.isExpired())) {
      // Lien partagé, ou statut publié depuis le dernier chargement.
      await cubit.load();
      if (!mounted) return;
      items = cubit.state.items;
    }
    final live = items.where((s) => !s.isExpired()).toList();
    final start = live.indexWhere((s) => s.id == widget.statusId);
    setState(() {
      _items = start < 0 ? const [] : live;
      _index = start < 0 ? 0 : start;
    });
    if (start >= 0) _show();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _progress.dispose();
    _dropVideo();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      state == AppLifecycleState.resumed ? _release('app') : _hold('app');

  // ---- Lecture ----

  void _show() {
    final turn = ++_turn;
    final status = _current;
    _dropVideo();
    _progress
      ..stop()
      ..value = 0;
    setState(() {
      _videoReady = _videoError = _waitingForTap = false;
      _drag = 0;
    });
    context.read<StatusesCubit>().viewed(status);
    _preloadNext();
    if (status.isVideo) {
      _startVideo(status, turn);
    } else {
      _resume();
    }
  }

  Future<void> _startVideo(ShopStatus status, int turn, {bool asked = false}) async {
    if (!asked && !await context.read<VideoAutoplayController>().allowed) {
      if (mounted && turn == _turn) setState(() => _waitingForTap = true);
      return;
    }
    if (!mounted || turn != _turn) return;
    setState(() => _waitingForTap = _videoError = false);
    final video = VideoPlayerController.networkUrl(Uri.parse(Env.resolveUrl(status.mediaUrl)!));
    _video = video;
    try {
      await video.initialize();
      if (!mounted || turn != _turn) return;
      await video.setVolume(_muted ? 0 : 1);
      if (!mounted || turn != _turn) return;
      video.addListener(_onVideo);
      setState(() => _videoReady = true);
      _resume();
    } catch (_) {
      if (mounted && turn == _turn) setState(() => _videoError = true);
    }
  }

  void _onVideo() {
    final v = _video?.value;
    if (v == null || !v.isInitialized || v.duration == Duration.zero) return;
    if (v.hasError) {
      if (!_videoError) setState(() => _videoError = true);
      return;
    }
    _progress.value = (v.position.inMilliseconds / v.duration.inMilliseconds).clamp(0, 1).toDouble();
    if (v.isCompleted) {
      _video?.removeListener(_onVideo);
      _next();
    }
  }

  void _dropVideo() {
    final v = _video;
    _video = null;
    v?.removeListener(_onVideo);
    v?.dispose();
  }

  void _preloadNext() {
    if (_index + 1 >= _items!.length) return;
    final url = Env.resolveUrl(_items![_index + 1].posterUrl);
    if (url != null) precacheImage(CachedNetworkImageProvider(url), context, onError: (_, _) {});
  }

  void _hold(String reason) {
    _holds.add(reason);
    _progress.stop();
    _video?.pause();
  }

  void _release(String reason) {
    _holds.remove(reason);
    _resume();
  }

  void _resume() {
    if (_holds.isNotEmpty || _closing || _items == null || _items!.isEmpty) return;
    if (_current.isVideo) {
      if (_videoReady) _video?.play();
    } else {
      _progress.forward();
    }
  }

  void _next() {
    if (_closing || !mounted) return;
    if (_index + 1 >= _items!.length) return _close();
    _index++;
    _show();
  }

  void _previous() {
    if (_index > 0) _index--;
    _show();
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    _progress.stop();
    _video?.pause();
    // Ouvert depuis un lien : rien derrière, on va à l'accueil.
    context.canPop() ? context.pop() : context.go(Routes.home);
  }

  // ---- Actions ----

  Future<void> _act() async {
    final status = _current;
    context.read<StatusesCubit>().record(status, StatusEvent.click);
    final product = status.product;
    switch (status.action) {
      case StatusAction.product when product != null:
        await _away(() => context.push(Routes.product(product.id), extra: product));
      case StatusAction.cart when product != null:
        context.read<CartBloc>().add(CartItemAdded(product.id));
      case StatusAction.chat when product != null:
        await _away(() => showAskSellerSheet(context, productId: product.id, productName: product.designation));
      case StatusAction.chat:
        _closing = true;
        context.go(Routes.messages);
      default:
        break;
    }
  }

  Future<void> _openProduct(Product p) {
    context.read<StatusesCubit>().record(_current, StatusEvent.click);
    return _away(() => context.push(Routes.product(p.id), extra: p));
  }

  /// Pause le temps d'un autre écran, puis reprend là où l'on était.
  Future<void> _away(Future<Object?> Function() open) async {
    _hold('away');
    await open();
    if (mounted) _release('away');
  }

  Future<void> _share(BuildContext button) async {
    final status = _current;
    final cubit = context.read<StatusesCubit>();
    final box = button.findRenderObject() as RenderBox?;
    final p = status.product;
    await _away(() async {
      final res = await SharePlus.instance.share(
        ShareParams(
          text: [
            status.caption ?? status.title,
            if (p != null) '${p.designation} — ${Fmt.price(p.priceTtc)}',
            '${Env.siteUrl}${Routes.status(status.id)}',
          ].join('\n'),
          subject: status.title,
          sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
      if (res.status != ShareResultStatus.dismissed) unawaited(cubit.record(status, StatusEvent.share));
      return null;
    });
  }

  void _toggleSound() {
    setState(() => _muted = !_muted);
    _video?.setVolume(_muted ? 0 : 1);
  }

  void _onCartNotice(BuildContext context, CartState state) {
    final n = state.notice!;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(n.message),
          backgroundColor: n.isError ? AppColors.danger : AppColors.brand,
          behavior: SnackBarBehavior.floating,
          persist: false,
          action: n.isError
              ? null
              : SnackBarAction(label: 'Voir le panier', onPressed: () => this.context.go(Routes.cart)),
        ),
      );
  }

  // ---- Affichage ----

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: BlocListener<CartBloc, CartState>(
        listenWhen: (a, b) => b.notice != null && a.notice != b.notice && !_holds.contains('away'),
        listener: _onCartNotice,
        child: Scaffold(
          backgroundColor: Colors.black,
          resizeToAvoidBottomInset: false,
          body: items == null
              ? const Center(child: CircularProgressIndicator(color: Colors.white))
              : items.isEmpty
              ? _Unavailable(onClose: _close)
              : _viewer(context, items),
        ),
      ),
    );
  }

  Widget _viewer(BuildContext context, List<ShopStatus> items) {
    final status = _current;
    return Transform.translate(
      offset: Offset(0, _drag),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _media(status),
          // Dégradés : texte blanc lisible sur n'importe quelle image.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x99000000), Color(0x00000000), Color(0x00000000), Color(0xCC000000)],
                  stops: [0, .18, .58, 1],
                ),
              ),
            ),
          ),
          Semantics(
            label: '${status.title}. ${status.caption ?? ''}',
            hint: 'Toucher à droite pour le suivant, à gauche pour le précédent',
            child: GestureDetector(
              key: const Key('status-gestures'),
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => d.localPosition.dx < MediaQuery.sizeOf(context).width * .3 ? _previous() : _next(),
              onLongPressStart: (_) => _hold('press'),
              onLongPressEnd: (_) => _release('press'),
              onLongPressCancel: () => _release('press'),
              onVerticalDragStart: (_) => _hold('drag'),
              onVerticalDragUpdate: (d) => setState(() => _drag = (_drag + d.delta.dy).clamp(0, double.infinity)),
              onVerticalDragEnd: (d) {
                if (_drag > 110 || (d.primaryVelocity ?? 0) > 700) return _close();
                setState(() => _drag = 0);
                _release('drag');
              },
              onVerticalDragCancel: () => _release('drag'),
            ),
          ),
          if (status.isVideo && (_waitingForTap || _videoError)) _playPrompt(status),
          SafeArea(child: Column(children: [_header(status, items.length), const Spacer(), _footer(status)])),
        ],
      ),
    );
  }

  Widget _media(ShopStatus status) {
    // L'image entière, sur elle-même assombrie : rien n'est coupé, sans bandes noires.
    final video = _video;
    return Stack(
      fit: StackFit.expand,
      children: [
        Opacity(opacity: .28, child: AppNetworkImage(status.posterUrl)),
        if (status.isVideo && _videoReady && video != null)
          Center(
            child: AspectRatio(aspectRatio: video.value.aspectRatio, child: VideoPlayer(video)),
          )
        else ...[
          AppPosterImage(status.posterUrl),
          if (status.isVideo && !_waitingForTap && !_videoError)
            const Center(child: CircularProgressIndicator(color: Colors.white)),
        ],
      ],
    );
  }

  Widget _playPrompt(ShopStatus status) {
    final mb = status.sizeBytes / (1024 * 1024);
    final size = mb < 1 ? '${(status.sizeBytes / 1024).ceil()} Ko' : '${mb.toStringAsFixed(1).replaceAll('.', ',')} Mo';
    return Center(
      child: Semantics(
        button: true,
        child: GestureDetector(
          onTap: () {
            _dropVideo();
            _startVideo(status, _turn, asked: true);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(40)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Icon(_videoError ? Icons.refresh_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 28),
                Text(
                  _videoError ? 'Réessayer' : 'Lire la vidéo · $size',
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(ShopStatus status, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 0),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(
              spacing: 3,
              children: [
                for (var i = 0; i < count; i++)
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: AnimatedBuilder(
                        animation: _progress,
                        builder: (_, _) => LinearProgressIndicator(
                          minHeight: 3,
                          value: i < _index ? 1 : (i > _index ? 0 : _progress.value),
                          color: Colors.white,
                          backgroundColor: const Color(0x59FFFFFF),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  status.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              if (status.isVideo)
                IconButton(
                  tooltip: _muted ? 'Activer le son' : 'Couper le son',
                  color: Colors.white,
                  onPressed: _toggleSound,
                  icon: Icon(_muted ? Icons.volume_off_rounded : Icons.volume_up_rounded),
                ),
              Builder(
                builder: (button) => IconButton(
                  tooltip: 'Partager',
                  color: Colors.white,
                  onPressed: () => _share(button),
                  icon: const Icon(Icons.share_rounded),
                ),
              ),
              IconButton(
                tooltip: 'Fermer',
                color: Colors.white,
                onPressed: _close,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _footer(ShopStatus status) {
    final p = status.product;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (status.caption != null)
            IgnorePointer(
              child: Text(
                status.caption!,
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 17, height: 1.35, fontWeight: FontWeight.w600),
              ),
            ),
          if (p != null) _ProductCard(product: p, onTap: () => _openProduct(p)),
          if (status.action != StatusAction.none)
            BlocSelector<CartBloc, CartState, bool>(
              selector: (s) => p != null && s.busyItems.contains(p.id),
              builder: (context, busy) => FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: busy ? null : _act,
                icon: Icon(switch (status.action) {
                  StatusAction.cart => Icons.add_shopping_cart_rounded,
                  StatusAction.chat => Icons.forum_rounded,
                  _ => Icons.arrow_forward_rounded,
                }),
                label: Text(switch (status.action) {
                  StatusAction.cart => p!.stockQuantity > 0 ? 'Ajouter au panier' : 'Pré-commander',
                  StatusAction.chat => 'Discuter avec l\'équipe',
                  _ => 'Voir la pièce',
                }),
              ),
            ),
        ],
      ),
    );
  }
}

/// Image entière (jamais recadrée), sans fond gris pendant le chargement.
class AppPosterImage extends StatelessWidget {
  const AppPosterImage(this.url, {super.key});

  final String url;

  @override
  Widget build(BuildContext context) => CachedNetworkImage(
    imageUrl: Env.resolveUrl(url)!,
    fit: BoxFit.contain,
    placeholder: (_, _) => const SizedBox.shrink(),
    errorWidget: (_, _, _) => const Center(child: Icon(Icons.wifi_off_rounded, color: Colors.white70, size: 40)),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
                child: SizedBox.square(dimension: 52, child: AppNetworkImage(product.thumbnailUrl)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.designation,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      Fmt.price(product.priceTtc),
                      style: TextStyle(color: AppColors.orangeDark, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            const Icon(Icons.hourglass_disabled_rounded, color: Colors.white70, size: 44),
            const Text(
              'Ce statut n\'est plus disponible.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
            ),
            FilledButton(onPressed: onClose, child: const Text('Voir la boutique')),
          ],
        ),
      ),
    );
  }
}
