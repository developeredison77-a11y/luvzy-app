import 'app_text.dart';
import '../validation/validators.dart';

extension ValidationMessages on AppText {
  String phoneError(PhoneError error) => switch (error) {
    PhoneError.required => validationMobileRequired,
    PhoneError.length => validationMobileLength,
    PhoneError.prefix => validationMobilePrefix,
  };

  String nameError(NameError error) => switch (error) {
    NameError.required => validationNameRequired,
    NameError.tooShort => validationNameMin,
    NameError.characters => validationNameCharacters,
  };

  String dateOfBirthError(DateOfBirthError error) => switch (error) {
    DateOfBirthError.required => validationDobRequired,
    DateOfBirthError.tooYoung => validationDobMinAge,
    DateOfBirthError.implausible => validationDobYear,
  };
}
