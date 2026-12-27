import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/call_lock_codes.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';

import '../../fakes/auth/fake_auth_repository.dart';

void main() {
  test(
    'refuses to sign out during a call and never reaches the server',
    () async {
      final repo = FakeAuthRepository();
      final signOut = SignOut(repo, callInProgress: () => true);

      await expectLater(
        signOut(),
        throwsA(
          isA<Failure>()
              .having((f) => f.kind, 'kind', FailureKind.conflict)
              .having((f) => f.code, 'code', CallLockCodes.signOutInCall),
        ),
      );
      expect(repo.signOutCalls, 0);
    },
  );

  test('signs out when no call is in progress', () async {
    final repo = FakeAuthRepository();
    await SignOut(repo, callInProgress: () => false)();
    expect(repo.signOutCalls, 1);
  });

  test('signs out when no call probe is wired', () async {
    final repo = FakeAuthRepository();
    await SignOut(repo)();
    expect(repo.signOutCalls, 1);
  });
}
