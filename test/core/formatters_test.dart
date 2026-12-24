import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/config/env.dart';
import 'package:gocab_mobile/core/utils/formatters.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  test('price formats francs CFA without decimals', () {
    expect(Fmt.price(212400), '212 400 FCFA');
    expect(Fmt.price(Fmt.parseAmount('180000.00')), '180 000 FCFA');
    expect(Fmt.price(null), '—');
  });

  test('API dates without zone are read as UTC', () {
    final d = Fmt.parseDate('2026-12-04T15:33:22.067454')!;
    expect(d.toUtc().hour, 15);
    expect(Fmt.parseDate('2026-12-05')!.day, 5);
  });

  test('relative API URLs are resolved against the API origin', () {
    expect(Env.resolveUrl('/api/v1/catalogue/photos/x'), '${Env.apiOrigin}/api/v1/catalogue/photos/x');
    expect(Env.resolveUrl('https://cdn.example/x.jpg'), 'https://cdn.example/x.jpg');
    expect(Env.resolveUrl(null), isNull);
  });
}
