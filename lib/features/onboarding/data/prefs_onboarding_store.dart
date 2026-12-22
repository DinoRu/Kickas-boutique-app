import 'package:shared_preferences/shared_preferences.dart';

import '../domain/onboarding_store.dart';

class PrefsOnboardingStore implements OnboardingStore {
  PrefsOnboardingStore._(this._prefs, this._seen);

  /// Lit la valeur enregistrée ; à attendre avant de créer le routeur.
  static Future<PrefsOnboardingStore> load([SharedPreferencesAsync? prefs]) async {
    final p = prefs ?? SharedPreferencesAsync();
    final seen = await p.getBool(_key).catchError((_) => null) ?? false;
    return PrefsOnboardingStore._(p, seen);
  }

  final SharedPreferencesAsync _prefs;
  bool _seen;
  static const _key = 'onboarding_seen_v1';

  @override
  bool get seen => _seen;

  @override
  Future<void> markSeen() async {
    _seen = true;
    await _prefs.setBool(_key, true).catchError((_) {});
  }
}
