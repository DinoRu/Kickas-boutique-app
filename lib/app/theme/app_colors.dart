import 'package:material_ui/material_ui.dart';

/// Couleurs de la boutique (même identité sur le site et l'application), en version claire et sombre.
///
/// La palette active suit le thème choisi (clair, sombre ou réglage du téléphone) : `PaletteScope`
/// la bascule et reconstruit les écrans, d'où des getters et non des constantes.
abstract final class AppColors {
  static _Palette _p = _Palette.light;

  static bool get isDark => identical(_p, _Palette.dark);

  /// Change la palette active. Renvoie `true` si elle a changé.
  static bool use(Brightness brightness) {
    final next = brightness == Brightness.dark ? _Palette.dark : _Palette.light;
    if (identical(next, _p)) return false;
    _p = next;
    return true;
  }

  /// Calcule [build] avec la palette de [brightness] sans changer la palette active (thèmes clair et sombre).
  static T scoped<T>(Brightness brightness, T Function() build) {
    final previous = _p;
    use(brightness);
    try {
      return build();
    } finally {
      _p = previous;
    }
  }

  // Texte et icônes
  static Color get ink => _p.ink;
  static Color get inkSoft => _p.inkSoft;
  static Color get muted => _p.muted;
  static Color get faint => _p.faint;

  // Fonds
  static Color get background => _p.background;
  static Color get surface => _p.surface;
  static Color get surfaceAlt => _p.surfaceAlt;
  static Color get border => _p.border;
  static Color get borderStrong => _p.borderStrong;

  /// Bleu nuit de la marque, pour les bandeaux et puces sélectionnées (texte blanc dessus).
  static Color get brand => _p.brand;
  static const brandSoft = Color(0xFF2A1F6E);

  // Accents
  static const orange = Color(0xFFF97316);
  static Color get orangeDark => _p.orangeDark;
  static Color get orangeSoft => _p.orangeSoft;
  static Color get green => _p.green;
  static Color get greenDark => _p.greenDark;
  static Color get greenSoft => _p.greenSoft;
  static Color get pro => _p.pro;
  static Color get proSoft => _p.proSoft;
  static Color get proInk => isDark ? const Color(0xFFC7D2FE) : const Color(0xFF312E81);
  static Color get proDecor => isDark ? const Color(0xFF34307A) : const Color(0xFFDDE3FF);
  static Color get orangeBorder => isDark ? const Color(0xFF7C3A12) : const Color(0xFFFED7AA);
  static Color get dangerBorder => isDark ? const Color(0xFF7F2A2A) : const Color(0xFFF5C2C2);
  static Color get warningBorder => isDark ? const Color(0xFF7A5A12) : const Color(0xFFFCD34D);
  static Color get danger => _p.danger;
  static Color get dangerSoft => _p.dangerSoft;
  static Color get warning => _p.warning;
  static Color get warningSoft => _p.warningSoft;
}

final class _Palette {
  const _Palette({
    required this.ink,
    required this.inkSoft,
    required this.muted,
    required this.faint,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.borderStrong,
    required this.brand,
    required this.orangeDark,
    required this.orangeSoft,
    required this.green,
    required this.greenDark,
    required this.greenSoft,
    required this.pro,
    required this.proSoft,
    required this.danger,
    required this.dangerSoft,
    required this.warning,
    required this.warningSoft,
  });

  final Color ink, inkSoft, muted, faint;
  final Color background, surface, surfaceAlt, border, borderStrong, brand;
  final Color orangeDark, orangeSoft, green, greenDark, greenSoft, pro, proSoft;
  final Color danger, dangerSoft, warning, warningSoft;

  static const light = _Palette(
    ink: Color(0xFF17123A),
    inkSoft: Color(0xFF2A1F6E),
    muted: Color(0xFF6B6590),
    faint: Color(0xFFB4B0CC),
    background: Color(0xFFF5F4FA),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF3F2FA),
    border: Color(0xFFE8E6F2),
    borderStrong: Color(0xFFD9D6EE),
    brand: Color(0xFF17123A),
    orangeDark: Color(0xFFC2410C),
    orangeSoft: Color(0xFFFFF4EA),
    green: Color(0xFF16A34A),
    greenDark: Color(0xFF15803D),
    greenSoft: Color(0xFFDCFCE7),
    pro: Color(0xFF4338CA),
    proSoft: Color(0xFFEEF2FF),
    danger: Color(0xFFB91C1C),
    dangerSoft: Color(0xFFFEF2F2),
    warning: Color(0xFF92400E),
    warningSoft: Color(0xFFFEF3C7),
  );

  static const dark = _Palette(
    ink: Color(0xFFEEECF8),
    inkSoft: Color(0xFFC9C3F2),
    muted: Color(0xFFA6A1C4),
    faint: Color(0xFF6C6790),
    background: Color(0xFF0F0D1C),
    surface: Color(0xFF1B1830),
    surfaceAlt: Color(0xFF242040),
    border: Color(0xFF302B4E),
    borderStrong: Color(0xFF433D66),
    brand: Color(0xFF231C55),
    orangeDark: Color(0xFFFB923C),
    orangeSoft: Color(0xFF3A2414),
    green: Color(0xFF16A34A),
    greenDark: Color(0xFF4ADE80),
    greenSoft: Color(0xFF12301F),
    pro: Color(0xFF6366F1),
    proSoft: Color(0xFF25224D),
    danger: Color(0xFFEF4444),
    dangerSoft: Color(0xFF3A1A1E),
    warning: Color(0xFFFCD34D),
    warningSoft: Color(0xFF3A2E12),
  );
}
