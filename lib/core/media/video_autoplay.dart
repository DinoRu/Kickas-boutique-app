import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Quand lancer les vidéos toutes seules : le forfait data se paie au mégaoctet.
enum VideoAutoplay { always, wifi, never }

/// Réglage « Lecture des vidéos », gardé sur le téléphone.
class VideoAutoplayController extends Cubit<VideoAutoplay> {
  VideoAutoplayController._(this._prefs, this._onWifi, super.initial);

  static Future<VideoAutoplayController> load([SharedPreferencesAsync? prefs]) async {
    final p = prefs ?? SharedPreferencesAsync();
    var value = VideoAutoplay.always;
    try {
      final saved = await p.getString(_key);
      value = VideoAutoplay.values.firstWhere((v) => v.name == saved, orElse: () => value);
    } catch (_) {}
    return VideoAutoplayController._(p, _checkWifi, value);
  }

  /// Sans enregistrement (tests).
  VideoAutoplayController.memory([VideoAutoplay value = VideoAutoplay.always, bool wifi = true])
    : this._(null, () async => wifi, value);

  final SharedPreferencesAsync? _prefs;
  final Future<bool> Function() _onWifi;
  static const _key = 'video_autoplay_v1';

  static Future<bool> _checkWifi() async {
    try {
      final types = await Connectivity().checkConnectivity();
      return types.contains(ConnectivityResult.wifi) || types.contains(ConnectivityResult.ethernet);
    } catch (_) {
      return false;
    }
  }

  Future<bool> get allowed async => switch (state) {
    VideoAutoplay.always => true,
    VideoAutoplay.never => false,
    VideoAutoplay.wifi => await _onWifi(),
  };

  Future<void> select(VideoAutoplay value) async {
    if (value == state) return;
    emit(value);
    try {
      await _prefs?.setString(_key, value.name);
    } catch (_) {}
  }
}
