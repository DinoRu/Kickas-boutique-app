import 'package:material_ui/material_ui.dart';

/// Icône par catégorie (catégorie sans photo, chargement de la photo).
IconData categoryIcon(String category) {
  final c = category.toLowerCase();
  if (c.contains('frein')) return Icons.album_outlined;
  if (c.contains('filtr')) return Icons.filter_alt_outlined;
  if (c.contains('lubri') || c.contains('huile')) return Icons.water_drop_outlined;
  if (c.contains('éclair') || c.contains('eclair')) return Icons.lightbulb_outline;
  if (c.contains('électr') || c.contains('electr')) return Icons.bolt_outlined;
  if (c.contains('allum')) return Icons.local_fire_department_outlined;
  if (c.contains('carross')) return Icons.directions_car_outlined;
  if (c.contains('suspens') || c.contains('direction')) return Icons.swap_vert;
  if (c.contains('refroid')) return Icons.ac_unit;
  if (c.contains('transm') || c.contains('embray')) return Icons.settings_outlined;
  if (c.contains('moteur')) return Icons.precision_manufacturing_outlined;
  return Icons.category_outlined;
}
