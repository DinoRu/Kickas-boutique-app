import 'package:intl/intl.dart';

/// Dates de la messagerie, comme sur WhatsApp : séparateurs « Aujourd'hui », « Hier », « Lundi »,
/// « 14 décembre » (« 14 décembre 2025 » une autre année) et heure « 09:34 » dans chaque bulle.
abstract final class ChatDates {
  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool sameDay(DateTime? a, DateTime? b) => a != null && b != null && _day(a) == _day(b);

  static String dayLabel(DateTime d, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final diff = _day(n).difference(_day(d)).inDays;
    if (diff == 0) return 'Aujourd\'hui';
    if (diff == 1) return 'Hier';
    if (diff > 1 && diff < 7) return _cap(DateFormat('EEEE', 'fr_FR').format(d));
    if (d.year == n.year) return DateFormat('d MMMM', 'fr_FR').format(d);
    return DateFormat('d MMMM y', 'fr_FR').format(d);
  }

  static String time(DateTime? d) => d == null ? '' : DateFormat('HH:mm', 'fr_FR').format(d);

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
