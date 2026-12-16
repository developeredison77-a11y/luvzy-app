import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:luvzy_app/core/text/formats.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
  });

  test('same key and locale returns the same instance', () {
    final a = cachedDateFormat('t-jm', 'en', () => DateFormat.jm('en'));
    final b = cachedDateFormat('t-jm', 'en', () => DateFormat.jm('en'));
    expect(identical(a, b), isTrue);
    expect(identical(jmFormat('en'), jmFormat('en')), isTrue);
    final n = cachedNumberFormat(
      't-dec',
      'en',
      () => NumberFormat('#,##0', 'en'),
    );
    expect(
      identical(
        n,
        cachedNumberFormat('t-dec', 'en', () => NumberFormat('#,##0', 'en')),
      ),
      isTrue,
    );
  });

  test('different locale or key returns a different instance', () {
    expect(identical(jmFormat('en'), jmFormat('hi')), isFalse);
    expect(identical(jmFormat('en'), mmmdFormat('en')), isFalse);
    expect(
      identical(
        cachedNumberFormat(
          't-x',
          'en',
          () => NumberFormat.decimalPattern('en'),
        ),
        cachedNumberFormat(
          't-x',
          'hi',
          () => NumberFormat.decimalPattern('hi'),
        ),
      ),
      isFalse,
    );
  });

  test('cached date formats match direct construction', () {
    final at = DateTime(2025, 12, 5, 20, 45);
    for (final locale in ['en', 'hi']) {
      expect(jmFormat(locale).format(at), DateFormat.jm(locale).format(at));
      expect(mmmdFormat(locale).format(at), DateFormat.MMMd(locale).format(at));
      expect(
        yMMMdFormat(locale).format(at),
        DateFormat.yMMMd(locale).format(at),
      );
      expect(
        yMMMMdFormat(locale).format(at),
        DateFormat.yMMMMd(locale).format(at),
      );
      expect(
        yMMMdJmFormat(locale).format(at),
        DateFormat.yMMMd(locale).add_jm().format(at),
      );
      expect(
        mmmdJmFormat(locale).format(at),
        DateFormat.MMMd(locale).add_jm().format(at),
      );
      // Repeated use stays stable (no mutation of the shared instance).
      expect(
        yMMMdJmFormat(locale).format(at),
        DateFormat.yMMMd(locale).add_jm().format(at),
      );
      expect(
        yMMMdFormat(locale).format(at),
        DateFormat.yMMMd(locale).format(at),
      );
    }
  });

  test('cached number format matches direct construction', () {
    final cached = cachedNumberFormat(
      't-inr|2',
      'en_IN',
      () => NumberFormat.currency(
        locale: 'en_IN',
        name: 'INR',
        symbol: '₹',
        decimalDigits: 2,
      ),
    );
    final direct = NumberFormat.currency(
      locale: 'en_IN',
      name: 'INR',
      symbol: '₹',
      decimalDigits: 2,
    );
    expect(cached.format(1240.5), direct.format(1240.5));
  });
}
