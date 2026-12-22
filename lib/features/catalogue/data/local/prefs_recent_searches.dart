import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/search/recent_searches.dart';
import '../../domain/search/search_text.dart';

class PrefsRecentSearches implements RecentSearches {
  PrefsRecentSearches([SharedPreferencesAsync? prefs]) : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;
  static const _key = 'recent_searches';
  static const max = 8;

  @override
  Future<List<String>> read() async => await _prefs.getStringList(_key) ?? const [];

  @override
  Future<List<String>> add(String text) async {
    final t = text.trim();
    if (t.isEmpty) return read();
    final key = normalizeSearch(t);
    final list = [t, ...(await read()).where((s) => normalizeSearch(s) != key)].take(max).toList();
    await _prefs.setStringList(_key, list);
    return list;
  }

  @override
  Future<List<String>> remove(String text) async {
    final list = (await read()).where((s) => s != text).toList();
    await _prefs.setStringList(_key, list);
    return list;
  }

  @override
  Future<void> clear() => _prefs.remove(_key);
}
