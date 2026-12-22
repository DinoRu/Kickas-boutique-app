import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';

/// Choix du thème (clair, sombre ou réglage du téléphone), enregistré sur l'appareil.
class ThemeController extends Cubit<ThemeMode> {
  ThemeController._(this._prefs, super.initial);

  /// Lit le choix enregistré ; à attendre avant d'afficher l'application (pas de flash de thème).
  static Future<ThemeController> load([SharedPreferencesAsync? prefs]) async {
    final p = prefs ?? SharedPreferencesAsync();
    ThemeMode mode = ThemeMode.system;
    try {
      mode = _decode(await p.getString(_key));
    } catch (_) {}
    return ThemeController._(p, mode);
  }

  /// Sans enregistrement (tests).
  ThemeController.memory([ThemeMode mode = ThemeMode.system]) : this._(null, mode);

  final SharedPreferencesAsync? _prefs;
  static const _key = 'theme_mode_v1';

  Future<void> select(ThemeMode mode) async {
    if (mode == state) return;
    emit(mode);
    try {
      await _prefs?.setString(_key, mode.name);
    } catch (_) {}
  }

  static ThemeMode _decode(String? v) =>
      ThemeMode.values.firstWhere((m) => m.name == v, orElse: () => ThemeMode.system);
}

/// Applique la palette du thème affiché à `AppColors` et reconstruit tous les écrans quand elle change
/// (y compris les widgets `const`, qui sinon garderaient les anciennes couleurs). L'état des écrans
/// (navigation, saisies, défilement) est conservé.
class PaletteScope extends StatefulWidget {
  const PaletteScope({super.key, required this.child});

  final Widget child;

  @override
  State<PaletteScope> createState() => _PaletteScopeState();
}

class _PaletteScopeState extends State<PaletteScope> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppColors.use(Theme.of(context).brightness)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        void rebuild(Element e) {
          e.markNeedsBuild();
          e.visitChildren(rebuild);
        }

        (context as Element).visitChildren(rebuild);
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
