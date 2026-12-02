import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/spotlight/data/datasources/spotlight_remote_data_source.dart';
import 'package:luvzy_app/modules/spotlight/data/models/spotlight_models.dart';

import '../../fakes/support/module_test_kit.dart';

void main() {
  test(
    'quote and booking use selected dates and client idempotency key',
    () async {
      final kit = ModuleTestKit();
      addTearDown(kit.dispose);
      kit.adapter.reply('POST', '/spotlight/quote', 200, {'data': {}});
      kit.adapter.reply('POST', '/spotlight/bookings', 200, {'data': {}});
      final remote = SpotlightRemoteDataSource(kit.api);
      const dates = ['2026-12-10', '2026-12-12'];
      await remote.quote(dates);
      await remote.book(dates: dates, idempotencyKey: 'synthetic-booking');
      expect(kit.adapter.sent('POST', '/spotlight/quote').single.json, {
        'dates': dates,
      });
      expect(kit.adapter.sent('POST', '/spotlight/bookings').single.json, {
        'dates': dates,
        'idempotency_key': 'synthetic-booking',
      });
    },
  );

  test('affordability and price come from the server quote', () {
    final quote = SpotlightQuoteModel.fromJson({
      'dates': ['2026-12-10'],
      'day_count': 1,
      'package': 'one_day',
      'coins': 40,
      'daily_rate': 40,
      'discount_coins': 0,
      'balance': 35,
      'missing_coins': 5,
      'remaining_balance': 0,
    });
    expect(quote.coins, 40);
    expect(quote.balance, 35);
    expect(quote.missingCoins, 5);
    expect(quote.affordable, isFalse);
  });
}
