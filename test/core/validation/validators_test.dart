import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/validation/validators.dart';

void main() {
  group('Indian phone validation', () {
    test(
      'accepts ten digits starting from 6 to 9',
      () => expect(validateIndianPhone('9876543210'), isNull),
    );
    test('rejects incorrect length and invalid prefix', () {
      expect(validateIndianPhone('1234567890'), PhoneError.prefix);
      expect(validateIndianPhone('98765'), PhoneError.length);
      expect(validateIndianPhone('  '), PhoneError.required);
    });
  });

  group('profile validation', () {
    test(
      'accepts names with letters, spaces, apostrophe and hyphen',
      () => expect(validateName("O'Neil-Rae"), isNull),
    );
    test('rejects punctuation-only names', () {
      expect(validateName('!!!'), NameError.characters);
      expect(validateName('A'), NameError.tooShort);
    });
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
    test('requires adult age and a plausible year', () {
      expect(
        validateAdultDate(DateTime(2010, 1, 1), today: DateTime(2026, 1, 1)),
        DateOfBirthError.tooYoung,
      );
      expect(
        validateAdultDate(DateTime(2000, 1, 1), today: DateTime(2026, 1, 1)),
        isNull,
      );
      expect(
        validateAdultDate(DateTime(1900, 1, 1), today: DateTime(2026, 1, 1)),
        DateOfBirthError.implausible,
      );
      expect(validateAdultDate(null), DateOfBirthError.required);
    });
  });
}
