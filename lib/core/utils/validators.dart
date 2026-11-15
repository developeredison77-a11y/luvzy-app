import '../config/demo_config.dart';

String? validateIndianPhone(String value) {
  final phone = value.trim();
  if (phone.isEmpty) return 'Please enter your mobile number.';
  if (!RegExp(r'^\d{10}$').hasMatch(phone)) {
    return 'Enter exactly 10 digits for your mobile number.';
  }
  if (!RegExp(r'^[6-9]').hasMatch(phone)) {
    return 'Mobile number should start with 6, 7, 8 or 9.';
  }
  return null;
}

String? validateNameValue(String value) {
  final name = value.trim();
  if (name.isEmpty) return 'Please enter your full name.';
  if (name.length < 2) return 'Name must contain at least 2 characters.';
  if (!RegExp(r"^[\p{L}][\p{L}\p{M} .'-]*$", unicode: true).hasMatch(name)) {
    return 'Use letters and spaces only (hyphens and apostrophes are allowed).';
  }
  return null;
}

int calculateAge(DateTime dateOfBirth, {DateTime? today}) {
  final now = today ?? DateTime.now();
  return now.year -
      dateOfBirth.year -
      ((now.month < dateOfBirth.month ||
              (now.month == dateOfBirth.month && now.day < dateOfBirth.day))
          ? 1
          : 0);
}

String? validateAdultDate(DateTime? dateOfBirth, {DateTime? today}) {
  if (dateOfBirth == null) return 'Please select your date of birth.';
  final age = calculateAge(dateOfBirth, today: today);
  if (age < DemoConfig.minimumAccountAge) {
    return 'You must be at least 18 years old to join.';
  }
  if (age > DemoConfig.maximumAccountAge) {
    return 'Please check the year in your date of birth.';
  }
  return null;
}

bool isQuarterRupee(double amount) =>
    (amount * 4 - (amount * 4).round()).abs() < 0.000001;
