import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/utils/validators.dart';

void main() {
  group('Indian phone validation', () {
    test(
      'accepts ten digits starting from 6 to 9',
      () => expect(validateIndianPhone('9876543210'), isNull),
    );
    test('rejects incorrect length and invalid prefix', () {
      expect(validateIndianPhone('1234567890'), contains('start with'));
      expect(validateIndianPhone('98765'), contains('exactly 10'));
    });
  });

  group('profile validation', () {
    test(
      'accepts names with letters, spaces, apostrophe and hyphen',
      () => expect(validateNameValue("O'Neil-Rae"), isNull),
    );
    test(
      'rejects punctuation-only names',
      () => expect(validateNameValue('!!!'), isNotNull),
    );
    test('calculates age before and after birthday', () {
      expect(
        calculateAge(DateTime(2000, 11, 11), today: DateTime(2026, 11, 10)),
        25,
      );
      expect(
        calculateAge(DateTime(2000, 11, 9), today: DateTime(2026, 11, 10)),
        26,
      );
    });
    test('requires adult age and supports quarter rupee amounts', () {
      expect(
        validateAdultDate(DateTime(2010, 1, 1), today: DateTime(2026, 1, 1)),
        contains('18'),
      );
      expect(
        validateAdultDate(DateTime(2000, 1, 1), today: DateTime(2026, 1, 1)),
        isNull,
      );
      expect(isQuarterRupee(500.25), isTrue);
      expect(isQuarterRupee(500.10), isFalse);
    });
  });
}
