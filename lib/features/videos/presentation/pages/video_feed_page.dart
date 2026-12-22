import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../auth/presentation/guest.dart';
import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/config/env.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/media/video_autoplay.dart';
import '../../../../core/utils/formatters.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../catalogue/presentation/product/widgets/ask_seller_sheet.dart';
import '../../domain/entities/shop_video.dart';
import '../bloc/video_feed_cubit.dart';
import '../widgets/feed_player.dart';
import '../widgets/video_slide.dart';

/// Vidéos en plein écran, à faire défiler vers le haut. [firstId] : vidéo ouverte (accueil, lien partagé).
///
/// Toucher : pause. Toucher deux fois : j'aime. La vidéo suivante est chargée d'avance, sauf si le
/// client limite la lecture automatique dans les paramètres.
class VideoFeedPage extends StatelessWidget {
  const VideoFeedPage({super.key, this.firstId});

  final String? firstId;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => VideoFeedCubit(sl())..load(first: firstId),
    child: const VideoFeedView(),
  );
}

class VideoFeedView extends StatefulWidget {
  const VideoFeedView({super.key});

  @override
  State<VideoFeedView> createState() => _VideoFeedViewState();
}

class _VideoFeedViewState extends State<VideoFeedView> with WidgetsBindingObserver {
  final _pages = PageController();
  final _players = <String, FeedPlayer>{};
  int _index = 0;
  bool _muted = false;

  /// Raisons d'être en pause : toucher, autre écran ouvert, application en arrière-plan.
  final _holds = <String>{};

  /// Invitation à faire défiler, à l'ouverture seulement.
  bool _hint = true;
  Timer? _hintTimer;

  VideoFeedCubit get _cubit => context.read<VideoFeedCubit>();
  List<ShopVideo> get _items => _cubit.state.items;
  ShopVideo? get _current => _index < _items.length ? _items[_index] : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hintTimer = Timer(const Duration(seconds: 5), () => setState(() => _hint = false));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hintTimer?.cancel();
    _pages.dispose();
    for (final p in _players.values) {
      p.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      state == AppLifecycleState.resumed ? _release('app') : _hold('app');

  // ---- Lecture ----

  /// Garde trois lecteurs (précédente, affichée, suivante), lance l'affichée, prépare la suivante.
  Future<void> _sync() async {
    final items = _items;
    final keep = {
      for (var i = _index - 1; i <= _index + 1; i++)
        if (i >= 0 && i < items.length) items[i].id,
    };
    _players.removeWhere((id, p) {
      if (keep.contains(id)) return false;
      // Après la reconstruction : l'écran sortant peut encore l'afficher.
      WidgetsBinding.instance.addPostFrameCallback((_) => p.dispose());
      return true;
    });
    for (final v in items.where((v) => keep.contains(v.id))) {
      _players[v.id] ??= FeedPlayer(v, onProgress: _onProgress);
    }
    final current = _current;
    _players.forEach((id, p) {
      if (id != current?.id) p.pause(rewind: true);
    });
    if (mounted) setState(() {});
    if (current == null) return;

    final at = _index;
    final autoplay = await context.read<VideoAutoplayController>().allowed;
    if (!mounted || at != _index) return;
    final player = _players[current.id];
    if (player == null) return;
    if (!autoplay && player.controller == null) {
      player.wait();
    } else {
      if (_holds.isEmpty) player.play();
      await player.prepare(muted: _muted);
      if (!mounted || at != _index) return;
    }
    if (at + 1 >= _items.length) return;
    final next = _items[at + 1];
    unawaited(precacheImage(CachedNetworkImageProvider(Env.resolveUrl(next.posterUrl)!), context, onError: (_, _) {}));
    if (autoplay) unawaited(_players[next.id]?.prepare(muted: _muted));
  }

  void _onProgress(ShopVideo video, Duration position, Duration total) {
    if (video.id != _current?.id) return;
    // Vue : deux secondes à l'écran, pas un simple passage.
    if (position >= const Duration(seconds: 2)) _cubit.record(video.id, VideoEvent.view);
    if (position >= total - const Duration(milliseconds: 600)) _cubit.record(video.id, VideoEvent.complete);
  }

  void _onPage(int index) {
    _index = index;
    _holds.remove('tap');
    _hint = false;
    HapticFeedback.selectionClick();
    if (index >= _items.length - 3) _cubit.loadMore();
    _sync();
  }

  void _hold(String reason) {
    _holds.add(reason);
    _players[_current?.id]?.pause();
  }

  void _release(String reason) {
    _holds.remove(reason);
    if (_holds.isEmpty) _players[_current?.id]?.play();
  }

  void _togglePlay() => _holds.contains('tap') ? _release('tap') : _hold('tap');

  void _start(FeedPlayer player) {
    _holds.remove('tap');
    player.play();
    player.retry(muted: _muted);
  }

  void _toggleSound() {
    setState(() => _muted = !_muted);
    for (final p in _players.values) {
      p.setMuted(_muted);
    }
  }

  // ---- Actions ----

  /// Pause le temps d'un autre écran, puis reprend.
  Future<void> _away(Future<Object?> Function() open) async {
    _hold('away');
    await open();
    if (mounted) _release('away');
  }

  void _openProduct(ShopVideo v) {
    _cubit.record(v.id, VideoEvent.click);
    _away(() => context.push(Routes.product(v.product!.id), extra: v.product));
  }

  void _addToCart(ShopVideo v) {
    _cubit.record(v.id, VideoEvent.click);
    context.read<CartBloc>().add(CartItemAdded(v.product!.id));
  }

  Future<void> _like(ShopVideo v, bool liked) async {
    if (!isSignedIn(context)) {
      await _away(() => ensureSignedIn(context));
      if (!mounted || !isSignedIn(context)) return;
    }
    await _cubit.setLiked(v.id, liked);
  }

  void _ask(ShopVideo v) {
    final p = v.product;
    if (p == null) return context.go(Routes.messages);
    _cubit.record(v.id, VideoEvent.click);
    _away(() => showAskSellerSheet(context, productId: p.id, productName: p.designation));
  }

  Future<void> _share(ShopVideo v, BuildContext button) async {
    final box = button.findRenderObject() as RenderBox?;
    final p = v.product;
    await _away(() async {
      final res = await SharePlus.instance.share(
        ShareParams(
          text: [
            v.title,
            if (p != null) '${p.designation} — ${Fmt.price(p.priceTtc)}',
            '${Env.siteUrl}${Routes.video(v.id)}',
          ].join('\n'),
          subject: v.title,
          sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
      if (res.status != ShareResultStatus.dismissed) unawaited(_cubit.record(v.id, VideoEvent.share));
      return null;
    });
  }

  void _close() => context.canPop() ? context.pop() : context.go(Routes.home);

  Future<void> _restart() async {
    await _cubit.load();
    if (!mounted || _cubit.state.error != null) return;
    _index = 0;
    if (_pages.hasClients) _pages.jumpToPage(0);
    _sync();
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
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MultiBlocListener(
        listeners: [
          BlocListener<CartBloc, CartState>(
            listenWhen: (a, b) => b.notice != null && a.notice != b.notice && !_holds.contains('away'),
            listener: _onCartNotice,
          ),
          BlocListener<VideoFeedCubit, VideoFeedState>(
            listenWhen: (a, b) => a.items.length != b.items.length || a.since != b.since,
            listener: (_, _) => _sync(),
          ),
        ],
        child: Scaffold(
          backgroundColor: Colors.black,
          resizeToAvoidBottomInset: false,
          body: BlocBuilder<VideoFeedCubit, VideoFeedState>(
            builder: (context, state) => Stack(
              fit: StackFit.expand,
              children: [
                if (state.items.isEmpty)
                  _FeedMessage.empty(state, onRetry: _restart, onClose: _close)
                else
                  PageView.builder(
                    controller: _pages,
                    scrollDirection: Axis.vertical,
                    allowImplicitScrolling: true,
                    onPageChanged: _onPage,
                    itemCount: state.items.length + 1,
                    itemBuilder: (_, i) => i < state.items.length
                        ? _slide(state.items[i])
                        : _FeedMessage.end(state, onRetry: _cubit.loadMore, onRestart: _restart, onClose: _close),
                  ),
                if (_hint && state.items.length > 1) const Positioned.fill(child: SwipeHint()),
                SafeArea(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Fermer les vidéos',
                          color: Colors.white,
                          onPressed: _close,
                          icon: const Icon(Icons.arrow_back_rounded, shadows: [Shadow(blurRadius: 6)]),
                        ),
                        const Text(
                          'Vidéos',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            shadows: [Shadow(blurRadius: 6)],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _slide(ShopVideo v) {
    final player = _players[v.id];
    return VideoSlide(
      key: ValueKey(v.id),
      video: v,
      player: player,
      muted: _muted,
      onTogglePlay: _togglePlay,
      onStart: player == null ? null : () => _start(player),
      onLike: (liked) => _like(v, liked),
      onSound: _toggleSound,
      onAsk: () => _ask(v),
      onShare: (button) => _share(v, button),
      onProduct: () => _openProduct(v),
      onCart: () => _addToCart(v),
    );
  }
}

/// Écran sans vidéo : chargement, erreur, fil vide ou fin du fil.
class _FeedMessage extends StatelessWidget {
  const _FeedMessage({required this.icon, required this.text, this.loading = false, this.actions = const []});

  factory _FeedMessage.empty(VideoFeedState state, {required VoidCallback onRetry, required VoidCallback onClose}) =>
      _FeedMessage(
        loading: state.error == null && state.since == null,
        icon: state.error == null ? Icons.videocam_off_rounded : Icons.wifi_off_rounded,
        text: state.error ?? 'Pas encore de vidéo. Revenez bientôt.',
        actions: [state.error == null ? ('Voir la boutique', onClose) : ('Réessayer', onRetry)],
      );

  factory _FeedMessage.end(
    VideoFeedState state, {
    required VoidCallback onRetry,
    required VoidCallback onRestart,
    required VoidCallback onClose,
  }) => state.hasMore
      ? _FeedMessage(
          loading: state.error == null,
          icon: Icons.wifi_off_rounded,
          text: state.error ?? '',
          actions: [('Réessayer', onRetry)],
        )
      : _FeedMessage(
          icon: Icons.check_circle_outline_rounded,
          text: 'Vous avez tout vu !',
          actions: [('Revoir depuis le début', onRestart), ('Voir la boutique', onClose)],
        );

  final IconData icon;
  final String text;
  final bool loading;
  final List<(String, VoidCallback)> actions;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator(color: Colors.white));
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Icon(icon, color: Colors.white70, size: 48),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
            ),
            for (final (i, (label, action)) in actions.indexed)
              i == 0
                  ? FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: AppColors.orange, foregroundColor: Colors.white),
                      onPressed: action,
                      child: Text(label),
                    )
                  : TextButton(
                      style: TextButton.styleFrom(foregroundColor: Colors.white),
                      onPressed: action,
                      child: Text(label),
                    ),
          ],
        ),
      ),
    );
  }
}
