import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/config/env.dart';
import '../../domain/entities/shop_video.dart';

/// Lecteur d'une vidéo du fil : préparé d'avance pour la suivante, en boucle une fois à l'écran.
class FeedPlayer extends ChangeNotifier {
  FeedPlayer(this.video, {required this.onProgress});

  final ShopVideo video;
  final void Function(ShopVideo video, Duration position, Duration total) onProgress;

  VideoPlayerController? controller;
  bool ready = false;
  bool failed = false;

  /// Lecture automatique refusée (réglage data) : le client touche « Lire la vidéo ».
  bool waiting = false;
  bool _play = false;
  bool _disposed = false;

  bool get playing => _play;

  Future<void> prepare({required bool muted}) async {
    if (controller != null) return;
    waiting = failed = false;
    final c = controller = VideoPlayerController.networkUrl(Uri.parse(Env.resolveUrl(video.mediaUrl)!));
    _changed();
    try {
      await c.initialize();
      if (_stale(c)) return;
      await c.setLooping(true);
      await c.setVolume(muted ? 0 : 1);
      if (_stale(c)) return;
      c.addListener(_tick);
      ready = true;
      if (_play) unawaited(c.play());
    } catch (_) {
      if (_stale(c)) return;
      failed = true;
    }
    _changed();
  }

  bool _stale(VideoPlayerController c) => _disposed || controller != c;

  void _tick() {
    final v = controller?.value;
    if (v == null) return;
    if (v.hasError && !failed) {
      failed = true;
      ready = false;
      _changed();
    } else if (_play && v.duration > Duration.zero) {
      onProgress(video, v.position, v.duration);
    }
  }

  void wait() {
    if (controller != null || waiting) return;
    waiting = true;
    _changed();
  }

  Future<void> retry({required bool muted}) async {
    _drop();
    await prepare(muted: muted);
  }

  void play() {
    if (_play) return;
    _play = true;
    if (ready) controller?.play();
    _changed();
  }

  void pause({bool rewind = false}) {
    if (_play) {
      _play = false;
      controller?.pause();
      _changed();
    }
    if (rewind && ready) controller?.seekTo(Duration.zero);
  }

  void setMuted(bool muted) => controller?.setVolume(muted ? 0 : 1);

  void _drop() {
    final c = controller;
    controller = null;
    ready = failed = false;
    c?.removeListener(_tick);
    c?.dispose();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _drop();
    super.dispose();
  }
}
