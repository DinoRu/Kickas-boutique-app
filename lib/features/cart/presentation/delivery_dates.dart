import 'package:intl/intl.dart';

/// Délais de livraison lisibles : « Aujourd'hui », « Demain », « D'ici le 18 décembre ».
abstract final class DeliveryDates {
  static String? short(int? days, {DateTime? now}) {
    if (days == null) return null;
    if (days <= 0) return 'Aujourd\'hui';
    if (days == 1) return 'Demain';
    final d = (now ?? DateTime.now()).add(Duration(days: days));
    return 'D\'ici le ${DateFormat('d MMMM', 'fr_FR').format(d)}';
  }

  /// Ligne du panier : « Livraison : demain », « Disponible aujourd'hui ».
  static String? line(int? days, {DateTime? now}) {
    final s = short(days, now: now);
    if (s == null) return null;
    if (days! <= 0) return 'Disponible aujourd\'hui';
    return 'Livraison : ${s[0].toLowerCase()}${s.substring(1)}';
  }
}
