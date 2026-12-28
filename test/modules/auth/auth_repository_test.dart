import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/auth/data/datasources/session_id_store.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/entities/otp.dart';
import 'package:luvzy_app/modules/auth/domain/entities/registration.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/request_otp.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';

void main() {
  late AuthStack stack;
  late List<SessionChange> changes;

  setUp(() {
    stack = AuthStack();
    changes = [];
    final subscription = stack.repository.sessionChanges.listen(changes.add);
    addTearDown(() async {
      await subscription.cancel();
      await stack.dispose();
    });
  });

  group('account lock', () {
    test('account_lock on the user payload becomes AccountLock', () async {
      stack.tokens.token = 'good';
      stack.adapter.reply('GET', '/auth/me', 200, {
        'user': userJson(id: 4, accountLock: 'deactivated'),
      });
      final deactivated = await stack.repository.refreshSession();
      expect(deactivated.lock, AccountLock.deactivated);
      expect(deactivated.gate, AccountGate.deactivated);
      stack.adapter.reply('GET', '/auth/me', 200, {
        'user': userJson(id: 4, accountLock: 'unverified'),
      });
      final unverified = await stack.repository.refreshSession();
      expect(unverified.lock, AccountLock.unverified);
      expect(unverified.gate, AccountGate.unverified);
      stack.adapter.reply('GET', '/auth/me', 200, {'user': userJson(id: 4)});
      final active = await stack.repository.refreshSession();
      expect(active.lock, AccountLock.none);
      expect(active.gate, AccountGate.active);
    });

    test('lock outranks pending verification and Host Terms', () {
      const account = Account(
        id: 1,
        name: 'A',
        role: Account.roleGirl,
        verificationPending: true,
        lock: AccountLock.unverified,
        hostTerms: HostTermsStatus(accepted: false, currentVersion: 'v1'),
      );
      expect(account.gate, AccountGate.unverified);
    });

    test(
      'OTP sign-in of a suspended member reports the locked account',
      () async {
        stack.adapter.reply('POST', '/auth/otp/verify', 200, {
          'token': 'locked-token',
          'user': userJson(id: 4, accountLock: 'deactivated'),
        });
        final result = await stack.repository.verifyLoginOtp(
          phone: '+919999999999',
          challengeId: 'c',
          otp: '123456',
        );
        final account = (result as OtpSignedIn).account;
        expect(account.gate, AccountGate.deactivated);
        expect(stack.tokens.token, 'locked-token');
        await settle();
        expect(changes, [SessionSignedIn(account)]);
      },
    );
  });

  group('OTP sign-in', () {
    // Port of the old API client test "OTP login stores the token;
    // registration_required does not".
    test(
      'OTP login stores the token; registration_required does not',
      () async {
        stack.adapter.reply('POST', '/auth/otp/verify', 200, {
          'token': 'new-token',
          'user': userJson(id: 3, name: 'Ravi', profileType: 'boy'),
        });
        final result = await stack.repository.verifyLoginOtp(
          phone: '+919999999999',
          challengeId: 'c',
          otp: '123456',
        );
        expect((result as OtpSignedIn).account.name, 'Ravi');
        expect(stack.tokens.token, 'new-token');
        final sent = stack.adapter.requests.single;
        expect(sent.headers.containsKey('authorization'), isFalse);
        expect(sent.json, {
          'phone': '+919999999999',
          'challenge_id': 'c',
          'otp': '123456',
        });
        await settle();
        expect(changes, [SessionSignedIn(result.account)]);

        stack.tokens.token = null;
        stack.adapter.reply('POST', '/auth/otp/verify', 202, {
          'registration_required': true,
          'challenge_id': 'c',
          'registration_token': '1234567890abcdefABCDEF1234',
          'message': 'Mobile number verified. Complete your profile.',
        });
        final pending = await stack.repository.verifyLoginOtp(
          phone: '+919999999999',
          challengeId: 'c',
          otp: '123456',
        );
        expect(
          pending,
          const OtpRegistrationRequired(
            phone: '+919999999999',
            challengeId: 'c',
            registrationToken: '1234567890abcdefABCDEF1234',
          ),
        );
        expect(stack.tokens.token, isNull);
      },
    );

    test('a code request sends +91 and returns the server notice', () async {
      stack.adapter.reply('POST', '/auth/otp/request', 202, {
        'challenge_id': '5f0c1f0e-6f7f-4b8b-8a43-4c1e9a8f2a10',
        'message': 'Demo mode: use 123456 as your verification code.',
      });
      final challenge = await RequestLoginOtp(stack.repository)('9876543210');
      expect(
        challenge,
        const OtpChallenge(
          challengeId: '5f0c1f0e-6f7f-4b8b-8a43-4c1e9a8f2a10',
          serverMessage: 'Demo mode: use 123456 as your verification code.',
        ),
      );
      expect(stack.adapter.requests.single.json, {'phone': '+919876543210'});
    });

    test('phone link sends a lower-case email, password and +91', () async {
      stack.adapter
        ..reply('POST', '/auth/phone/link/request', 202, {
          'challenge_id': 'link-1',
          'message': 'Code sent.',
        })
        ..reply('POST', '/auth/phone/link/verify', 200, {
          'token': 'linked',
          'user': userJson(id: 9, name: 'Asha'),
        });
      await RequestPhoneLinkOtp(stack.repository)(
        email: ' Asha@Example.COM ',
        password: 'secret',
        nationalDigits: '9876543210',
      );
      expect(stack.adapter.requests.first.json, {
        'email': 'asha@example.com',
        'password': 'secret',
        'phone': '+919876543210',
      });
      final account = await stack.repository.verifyPhoneLinkOtp(
        phone: '+919876543210',
        challengeId: 'link-1',
        otp: '123456',
      );
      expect(account.id, 9);
      expect(stack.tokens.token, 'linked');
    });

    test('422 keeps Laravel field errors; 503 the server message', () async {
      stack.adapter
        ..reply('POST', '/auth/otp/request', 422, {
          'message': 'The phone field must be a valid number.',
          'errors': {
            'phone': ['The phone field must be a valid number.'],
          },
        })
        ..reply('POST', '/auth/otp/verify', 503, {
          'message': 'Verification codes are unavailable.',
        });
      await expectLater(
        stack.repository.requestLoginOtp('+911234'),
        throwsA(
          isA<Failure>()
              .having((f) => f.kind, 'kind', FailureKind.validation)
              .having(
                (f) => f.fieldError('phone'),
                'phone',
                'The phone field must be a valid number.',
              ),
        ),
      );
      await expectLater(
        stack.repository.verifyLoginOtp(
          phone: '+919999999999',
          challengeId: 'c',
          otp: '000000',
        ),
        throwsA(
          isA<Failure>().having(
            (f) => f.serverMessage,
            'message',
            'Verification codes are unavailable.',
          ),
        ),
      );
    });

    test('a 200 without a token is an unreadable answer', () async {
      stack.adapter.reply('POST', '/auth/otp/verify', 200, {
        'user': userJson(),
      });
      await expectLater(
        stack.repository.verifyLoginOtp(
          phone: '+919999999999',
          challengeId: 'c',
          otp: '123456',
        ),
        throwsA(
          isA<Failure>().having((f) => f.kind, 'kind', FailureKind.badResponse),
        ),
      );
      expect(stack.tokens.token, isNull);
    });
  });

  test('registration sends the form and stores the token', () async {
    stack.adapter.reply('POST', '/auth/register', 201, {
      'token': 'tok',
      'user': userJson(id: 3, name: 'Asha Rao', verification: 'pending'),
    });
    final account = await stack.repository.register(
      Registration(
        phone: '+919999999999',
        challengeId: '5f0c1f0e-6f7f-4b8b-8a43-4c1e9a8f2a10',
        registrationToken: '1234567890abcdefABCDEF1234',
        name: ' Asha Rao ',
        city: ' Kochi ',
        accountType: 'girl',
        dateOfBirth: DateTime(1999, 4, 2),
        adultConsent: true,
      ),
    );
    expect(account.gate, AccountGate.verificationPending);
    expect(stack.tokens.token, 'tok');
    expect(stack.adapter.requests.single.json, {
      'phone': '+919999999999',
      'challenge_id': '5f0c1f0e-6f7f-4b8b-8a43-4c1e9a8f2a10',
      'registration_token': '1234567890abcdefABCDEF1234',
      'name': 'Asha Rao',
      'city': 'Kochi',
      'account_type': 'girl',
      'date_of_birth': '1999-04-02',
      'notifications_enabled': false,
      'adult_consent': true,
    });
  });

  group('account', () {
    test('/auth/me is read into the account and its gate', () async {
      stack.tokens.token = 'good';
      stack.adapter.reply('GET', '/auth/me', 200, {
        'user': {
          ...userJson(id: 5, hostTerms: hostTermsJson()),
          'photo': 'http://backend.internal/api/v1/home/profiles/5/photo',
          'date_of_birth': '1999-04-02',
        },
      });
      final account = await stack.repository.currentAccount();
      expect(account.id, 5);
      expect(account.dateOfBirth, DateTime(1999, 4, 2));
      expect(account.photoUrl, 'https://api.test/api/v1/home/profiles/5/photo');
      expect(account.hostTerms?.currentVersion, '2026-11-24');
      expect(account.gate, AccountGate.hostTermsRequired);
      // Cached: no second request.
      await stack.repository.currentAccount();
      expect(stack.adapter.requests, hasLength(1));
    });

    test('refreshSession reports the account; concurrent calls share one '
        'request', () async {
      stack.tokens.token = 'good';
      stack.adapter.reply('GET', '/auth/me', 200, {'user': userJson(id: 5)});
      final results = await Future.wait([
        stack.repository.refreshSession(),
        stack.repository.refreshSession(),
      ]);
      expect(results.first, results.last);
      expect(stack.adapter.sent('GET', '/auth/me'), hasLength(1));
      await settle();
      expect(changes, [SessionAccountUpdated(results.first)]);
    });

    test('a 403 gate keeps the token and reports the lock', () async {
      stack.tokens.token = 'good';
      stack.adapter
        ..reply('GET', '/wallet', 403, {
          'message': 'Please accept the Host Terms.',
          'code': 'host_terms_required',
        })
        ..reply('GET', '/home', 403, {
          'message': 'Waiting for verification.',
          'code': 'verification_pending',
        });
      await expectLater(stack.client.get('/wallet'), throwsA(anything));
      await expectLater(stack.client.get('/home'), throwsA(anything));
      await settle();
      expect(changes, const [
        SessionLocked(AccessLock.hostTermsRequired),
        SessionLocked(AccessLock.verificationPending),
      ]);
      expect(stack.tokens.token, 'good');
    });

    test('403 account lock codes keep the token and report the lock', () async {
      stack.tokens.token = 'good';
      stack.adapter
        ..reply('GET', '/wallet', 403, {
          'message': 'Your account has been deactivated.',
          'code': 'account_deactivated',
        })
        ..reply('GET', '/home', 403, {
          'message': 'Your account is no longer verified.',
          'code': 'account_unverified',
        });
      await expectLater(stack.client.get('/wallet'), throwsA(anything));
      await expectLater(stack.client.get('/home'), throwsA(anything));
      await settle();
      expect(changes, const [
        SessionLocked(AccessLock.deactivated),
        SessionLocked(AccessLock.unverified),
      ]);
      expect(stack.tokens.token, 'good');
    });

    test('403 age codes keep the token and report the lock', () async {
      stack.tokens.token = 'good';
      stack.adapter
        ..reply('GET', '/wallet', 403, {
          'message': 'Confirm your date of birth.',
          'code': 'date_of_birth_required',
        })
        ..reply('GET', '/home', 403, {
          'message': 'Adults only.',
          'code': 'age_restricted',
        });
      await expectLater(stack.client.get('/wallet'), throwsA(anything));
      await expectLater(stack.client.get('/home'), throwsA(anything));
      await settle();
      expect(changes, const [
        SessionLocked(AccessLock.dateOfBirthRequired),
        SessionLocked(AccessLock.ageRestricted),
      ]);
      expect(stack.tokens.token, 'good');
    });

    test('age_check is read and the date of birth is posted', () async {
      stack.tokens.token = 'good';
      stack.adapter
        ..reply('GET', '/auth/me', 200, {
          'user': userJson(ageCheck: 'required'),
        })
        ..reply('POST', '/profile/date-of-birth', 200, {'age_check': null});
      final account = await stack.repository.currentAccount();
      expect(account.ageCheck, AgeCheck.required);
      await stack.repository.confirmDateOfBirth(DateTime(1995, 6, 5));
      expect(
        stack.adapter.sent('POST', '/profile/date-of-birth'),
        hasLength(1),
      );
    });

    test('a 401 with a code ends the session with its notice', () async {
      stack.tokens.token = 'good';
      stack.adapter.reply('GET', '/wallet', 401, {
        'message': 'Your account is not active.',
        'code': 'account_inactive',
      });
      await expectLater(stack.client.get('/wallet'), throwsA(anything));
      await settle();
      expect(changes, const [
        SessionEnded(notice: 'Your account is not active.'),
      ]);
    });

    test('restore: rejected token carries the coded notice', () async {
      stack.tokens.token = 'old';
      stack.adapter.reply('GET', '/auth/me', 401, {
        'message': 'Your account is not active.',
        'code': 'account_inactive',
      });
      expect(
        await stack.repository.restore(),
        const SessionRejected(notice: 'Your account is not active.'),
      );
      expect(stack.tokens.token, isNull);
    });

    test('restore: a server error keeps the token (offline)', () async {
      stack.tokens.token = 'good';
      stack.adapter.reply('GET', '/auth/me', 500, {'message': 'Oops'});
      expect(await stack.repository.restore(), const SessionRestoredOffline());
      expect(stack.tokens.token, 'good');
    });
  });

  group('session id', () {
    void replySignIn() => stack.adapter.reply('POST', '/auth/otp/verify', 200, {
      'token': 'new-token',
      'user': userJson(id: 3, name: 'Ravi', profileType: 'boy'),
    });

    Future<void> signIn() => stack.repository.verifyLoginOtp(
      phone: '+919999999999',
      challengeId: 'c',
      otp: '123456',
    );

    test('none before a sign-in', () async {
      expect(await stack.repository.sessionId(), isNull);
    });

    test('a sign-in creates one and a second sign-in changes it', () async {
      replySignIn();
      await signIn();
      final first = await stack.repository.sessionId();
      expect(first, isNotNull);
      expect(await SessionIdStore(stack.sessionStorage).read(), first);

      replySignIn();
      await signIn();
      expect(await stack.repository.sessionId(), isNot(first));
    });

    test('sign-out clears it', () async {
      replySignIn();
      await signIn();
      stack.adapter.reply('POST', '/auth/logout', 200, {'message': 'Bye.'});
      await stack.repository.signOut();
      expect(await stack.repository.sessionId(), isNull);
    });

    test('ending the session (closed account) clears it', () async {
      replySignIn();
      await signIn();
      await stack.repository.endSession();
      expect(await stack.repository.sessionId(), isNull);
    });
  });

  group('sign out', () {
    test('logout is sent and the token cleared', () async {
      stack.tokens.token = 'good';
      stack.adapter.reply('POST', '/auth/logout', 200, {'message': 'Bye.'});
      await stack.repository.signOut();
      expect(
        stack.adapter
            .sent('POST', '/auth/logout')
            .single
            .headers['authorization'],
        'Bearer good',
      );
      expect(stack.tokens.token, isNull);
      await settle();
      expect(changes, const [SessionEnded()]);
    });

    test('the token is cleared even when logout fails', () async {
      stack.tokens.token = 'good';
      stack.adapter.on(
        'POST',
        '/auth/logout',
        (_) => throw const SocketException('offline'),
      );
      await stack.repository.signOut();
      expect(stack.tokens.token, isNull);
      await settle();
      expect(changes, const [SessionEnded()]);
    });

    test('a closed account ends the session with the server message', () async {
      stack.tokens.token = 'good';
      await stack.repository.endSession(notice: ' Your account was deleted. ');
      expect(stack.tokens.token, isNull);
      expect(stack.adapter.requests, isEmpty);
      await settle();
      expect(changes, const [
        SessionEnded(notice: 'Your account was deleted.'),
      ]);
    });
  });

  test('setup saves the first-profile details with the account city', () async {
    stack.tokens.token = 'good';
    stack.adapter
      ..reply('GET', '/auth/me', 200, {'user': userJson(city: 'Kochi')})
      ..reply('PATCH', '/home/profile', 200, {'message': 'Saved.'});
    await stack.repository.completeSetup(
      ProfileSetup(
        dateOfBirth: DateTime(2000, 1, 9),
        bio: '  Hello  ',
        interests: const ['Music', 'Art'],
      ),
    );
    expect(stack.adapter.sent('PATCH', '/home/profile').single.json, {
      'date_of_birth': '2000-01-09',
      'city': 'Kochi',
      'bio': 'Hello',
      'interests': ['Music', 'Art'],
    });
  });
}
