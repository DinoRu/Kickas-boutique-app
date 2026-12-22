import 'package:flutter/services.dart';

/// Opérateurs mobiles ivoiriens, reconnus aux deux premiers chiffres (numérotation à 10 chiffres).
enum CiOperator {
  orange('07', 'Orange', 0xFFFF7900),
  mtn('05', 'MTN', 0xFFFFCC00),
  moov('01', 'Moov', 0xFF0057A8);

  const CiOperator(this.prefix, this.label, this.color);

  final String prefix;
  final String label;
  final int color;

  static CiOperator? of(String digits) {
    if (digits.length < 2) return null;
    for (final o in values) {
      if (digits.startsWith(o.prefix)) return o;
    }
    return null;
  }
}

abstract final class CiPhone {
  static const length = 10;

  /// Garde les 10 chiffres nationaux : « +225 07 58… », « 00225… », « 0758… ».
  static String digits(String raw) {
    var d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('00225')) d = d.substring(5);
    if (d.startsWith('225') && d.length == 13) d = d.substring(3);
    return d;
  }

  /// `0758123456` → `07 58 12 34 56` (accepte un numéro incomplet).
  static String format(String digits) {
    final b = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i.isEven) b.write(' ');
      b.write(digits[i]);
    }
    return b.toString();
  }

  /// Message d'erreur, ou `null` si le numéro est un mobile ivoirien valide.
  static String? validate(String digits) {
    if (digits.isEmpty) return 'Saisissez votre numéro de téléphone.';
    if (digits.length >= 2 && CiOperator.of(digits) == null) {
      return 'Un numéro mobile commence par 07, 05 ou 01.';
    }
    if (digits.length != length) return 'Le numéro doit avoir 10 chiffres.';
    return null;
  }
}

/// Saisie au format « 07 58 12 34 56 » : chiffres seulement, 10 au plus, espaces automatiques.
class CiPhoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = CiPhone.digits(newValue.text);
    if (d.length > CiPhone.length) d = d.substring(0, CiPhone.length);
    final text = CiPhone.format(d);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
