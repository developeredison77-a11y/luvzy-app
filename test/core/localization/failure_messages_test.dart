import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_exception.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/core/validation/validators.dart';

void main() {
  const en = appText;

  test('a server message is shown exactly as received', () {
    expect(
      en.failureMessage(
        const Failure(FailureKind.conflict, serverMessage: 'Ananya is busy.'),
      ),
      'Ananya is busy.',
    );
  });

  test('without a server message each kind has its own text', () {
    expect(
      en.failureMessage(const Failure(FailureKind.unavailable)),
      'This feature is temporarily unavailable.',
    );
    expect(
      en.failureMessage(const Failure(FailureKind.network)),
      contains('Could not reach LUVZY'),
    );
    expect(
      en.failureMessage(const Failure(FailureKind.timeout)),
      contains('taking too long'),
    );
    expect(
      en.failureMessage(const Failure(FailureKind.server, serverMessage: ' ')),
      'The LUVZY service ran into a problem. Please try again.',
    );
    final texts = {
      for (final kind in FailureKind.values)
        kind: en.failureMessage(Failure(kind)),
    };
    expect(texts.values.every((text) => text.isNotEmpty), isTrue);
  });

  test('a missing token reads "sign in", a 401 reads "session expired"', () {
    expect(
      en.failureMessage(
        const ApiException(
          ApiErrorKind.unauthenticated,
          statusCode: 401,
          data: {'code': ApiException.tokenMissingCode},
        ).toFailure(),
      ),
      'Sign in to continue.',
    );
    expect(
      en.failureMessage(const Failure(FailureKind.unauthenticated)),
      'Your session has expired. Sign in again.',
    );
  });

  test('validation codes map to their messages', () {
    expect(en.phoneError(PhoneError.prefix), contains('start with'));
    expect(en.nameError(NameError.tooShort), contains('2 characters'));
    expect(en.dateOfBirthError(DateOfBirthError.tooYoung), contains('18'));
  });
}
