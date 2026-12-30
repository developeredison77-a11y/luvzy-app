import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/format/rupee_format.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/format/coin_formats.dart';

void main() {
  test('rupee amounts always show two decimals', () {
    expect(formatMoneyMinor('en', 2000, 'INR'), '₹20.00');
    expect(formatMoneyMinor('en', 4950, 'INR'), '₹49.50');
    expect(formatRupees('en', '20'), '₹20.00');
  });
}
