import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/app/theme/app_colors.dart';
import 'package:gocab_mobile/app/theme/app_theme.dart';
import 'package:gocab_mobile/app/theme/theme_controller.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() => AppColors.use(Brightness.light));

  test('la palette suit la luminosité choisie', () {
    expect(AppColors.use(Brightness.dark), isTrue);
    expect(AppColors.isDark, isTrue);
    expect(AppColors.surface.computeLuminance(), lessThan(0.1));
    expect(AppColors.ink.computeLuminance(), greaterThan(0.7));
    expect(AppColors.use(Brightness.dark), isFalse);
    AppColors.use(Brightness.light);
    expect(AppColors.surface, const Color(0xFFFFFFFF));
  });

  test('les thèmes clair et sombre ne changent pas la palette active', () {
    final dark = AppTheme.dark();
    expect(dark.brightness, Brightness.dark);
    expect(dark.scaffoldBackgroundColor.computeLuminance(), lessThan(0.05));
    expect(AppColors.isDark, isFalse);
    expect(AppTheme.light().scaffoldBackgroundColor, const Color(0xFFF5F4FA));
  });

  test('le choix du thème est émis', () async {
    final c = ThemeController.memory();
    expect(c.state, ThemeMode.system);
    await c.select(ThemeMode.dark);
    expect(c.state, ThemeMode.dark);
  });
}
