/// Form checks that return an error code (never text); pages show the
/// matching `l10n.phoneError` / `nameError` / `dateOfBirthError` message.
library;

enum PhoneError { required, length, prefix }

enum NameError { required, tooShort, characters }

enum DateOfBirthError { required, tooYoung, implausible }

abstract final class AccountAge {
  static const minimum = 18;
  static const maximum = 110;

  /// The latest date of birth that is [minimum] years old today. 29 Feb
  /// falls back to 28 Feb in a non-leap year (never rolls into March).
  static DateTime latestBirthDate({DateTime? today}) {
    final now = today ?? DateTime.now();
    final year = now.year - minimum;
    final lastDay = DateTime(year, now.month + 1, 0).day;
    return DateTime(year, now.month, now.day > lastDay ? lastDay : now.day);
  }
}

/// A ten-digit Indian mobile number starting with 6, 7, 8 or 9.
PhoneError? validateIndianPhone(String value) {
  final phone = value.trim();
  if (phone.isEmpty) return PhoneError.required;
  if (!RegExp(r'^\d{10}$').hasMatch(phone)) return PhoneError.length;
  if (!RegExp(r'^[6-9]').hasMatch(phone)) return PhoneError.prefix;
  return null;
}

/// Letters (any script) and spaces; hyphens and apostrophes allowed.
NameError? validateName(String value) {
  final name = value.trim();
  if (name.isEmpty) return NameError.required;
  if (name.length < 2) return NameError.tooShort;
  if (!RegExp(r"^[\p{L}][\p{L}\p{M} .'-]*$", unicode: true).hasMatch(name)) {
    return NameError.characters;
  }
  return null;
}

int calculateAge(DateTime dateOfBirth, {DateTime? today}) {
  final now = today ?? DateTime.now();
  final beforeBirthday =
      now.month < dateOfBirth.month ||
      (now.month == dateOfBirth.month && now.day < dateOfBirth.day);
  return now.year - dateOfBirth.year - (beforeBirthday ? 1 : 0);
}

DateOfBirthError? validateAdultDate(DateTime? dateOfBirth, {DateTime? today}) {
  if (dateOfBirth == null) return DateOfBirthError.required;
  final age = calculateAge(dateOfBirth, today: today);
  if (age < AccountAge.minimum) return DateOfBirthError.tooYoung;
  if (age > AccountAge.maximum) return DateOfBirthError.implausible;
  return null;
}
