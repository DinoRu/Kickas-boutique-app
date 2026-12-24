import 'package:intl/intl.dart';

/// Formats français utilisés partout (prix en francs CFA, dates).
abstract final class Fmt {
  static final _money = NumberFormat.decimalPattern('fr_FR');

  /// Montants de l'API : chaînes décimales (`"180000.00"`).
  static num? parseAmount(Object? value) => switch (value) {
    null => null,
    final num n => n,
    final String s => num.tryParse(s),
    _ => null,
  };

  /// `212 400 FCFA` ; arrondi au franc (le XOF n'a pas de centimes).
  static String price(num? amount) {
    if (amount == null) return '—';
    return '${_money.format(amount.round()).replaceAll(' ', ' ')} FCFA';
  }

  /// Les dates de l'API sont en UTC sans fuseau.
  static DateTime? parseDate(String? iso) {
    if (iso == null) return null;
    final hasZone = RegExp(r'([zZ]|[+-]\d\d:?\d\d)$').hasMatch(iso);
    final isDateOnly = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(iso);
    if (isDateOnly) return DateTime.tryParse(iso);
    return DateTime.tryParse(hasZone ? iso : '${iso}Z')?.toLocal();
  }

  static String date(DateTime? d) => d == null ? '—' : DateFormat('dd/MM/yyyy', 'fr_FR').format(d);

  /// « décembre 2026 »
  static String monthYear(DateTime? d) => d == null ? '—' : DateFormat('MMMM yyyy', 'fr_FR').format(d);

  /// « +225 07 98 43 39 27 » : indicatif puis groupes de deux chiffres.
  static String phone(String raw) {
    final m = RegExp(r'^\+(225)(\d+)$').firstMatch(raw.replaceAll(RegExp(r'[\s.-]'), ''));
    if (m == null) return raw;
    final digits = m.group(2)!;
    final pairs = [
      for (var i = 0; i < digits.length; i += 2) digits.substring(i, i + 2 > digits.length ? digits.length : i + 2),
    ];
    return '+${m.group(1)} ${pairs.join(' ')}';
  }

  static String dateTime(DateTime? d) => d == null ? '—' : DateFormat("dd/MM/yyyy 'à' HH:mm", 'fr_FR').format(d);

  /// « 14:05 », « hier », « lun. », « 12/11/2026 » selon l'ancienneté.
  static String shortWhen(DateTime? d, {DateTime? now}) {
    if (d == null) return '';
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return DateFormat('HH:mm', 'fr_FR').format(d);
    if (diff == 1) return 'hier';
    if (diff < 6) return DateFormat('EEE', 'fr_FR').format(d);
    return date(d);
  }

  static String? deliveryDelay(int? days) {
    if (days == null) return null;
    if (days == 0) return 'Disponible immédiatement';
    return 'Livraison sous $days jour${days > 1 ? 's' : ''}';
  }
}
