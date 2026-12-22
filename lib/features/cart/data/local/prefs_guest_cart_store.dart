import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/guest_cart_store.dart';

class PrefsGuestCartStore implements GuestCartStore {
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();
  static const _key = 'guest_cart_v1';

  @override
  Future<Map<String, int>> read() async {
    try {
      final raw = await _prefs.getString(_key);
      if (raw == null) return {};
      return {
        for (final MapEntry(:key, :value) in (jsonDecode(raw) as Map<String, dynamic>).entries)
          if (value is int && value > 0) key: value,
      };
    } catch (_) {
      return {}; // illisible : panier vide plutôt qu'une erreur à chaque ouverture
    }
  }

  @override
  Future<void> write(Map<String, int> lines) =>
      lines.isEmpty ? _prefs.remove(_key) : _prefs.setString(_key, jsonEncode(lines));
}
