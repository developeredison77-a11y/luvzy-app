import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/auth/presentation/screens/auth_screens.dart';
import 'package:luvzy_app/features/profile/data/profile_models.dart';
import 'package:luvzy_app/features/profile/data/profile_repository.dart';
import 'package:luvzy_app/features/profile/presentation/screens/profile_screens.dart';
import 'package:luvzy_app/features/profile/presentation/state/demo_controller.dart';
import 'package:luvzy_app/features/profile/presentation/state/profile_providers.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

Map<String, Object?> _account({
  String? dob = '1998-04-02',
  String city = 'Mumbai',
}) => {
  'user': {
    'id': 1,
    'name': 'Asha Rao',
    'email': null,
    'profile_type': 'girl',
    'date_of_birth': dob,
    'city': city,
    'photo': 'http://localhost/api/v1/home/profiles/1/photo',
    'notifications_enabled': true,
  },
};

Map<String, Object?> _home({bool online = true}) => {
  'profile': {
    'id': 1,
    'name': 'Asha Rao',
    'bio': 'Coffee and mountains.',
    'work': 'Architect',
    'interests': ['Music', 'Hiking'],
    'online': online,
  },
};

FakeTransport _profileTransport({String? dob = '1998-04-02'}) => FakeTransport()
  ..reply('GET', '/app/auth/me', 200, _account(dob: dob))
  ..reply('GET', '/home', 200, _home())
  ..reply('GET', '/home/profile/photo/status', 200, {
    'status': 'pending',
    'reason': null,
    'submitted_at': '2026-11-19T10:00:00+00:00',
    'reviewed_at': null,
    'photo': 'http://localhost/api/v1/home/profiles/1/photo',
  });

void main() {
  group('ProfileRepository', () {
    test(
      'merges /app/auth/me with the /home profile and re-roots the photo',
      () async {
        final profile = await ProfileRepository(
          testApi(_profileTransport()),
        ).load();
        expect(profile.name, 'Asha Rao');
        expect(profile.role, 'girl');
        expect(profile.city, 'Mumbai');
        expect(profile.bio, 'Coffee and mountains.');
        expect(profile.occupation, 'Architect');
        expect(profile.interests, ['Music', 'Hiking']);
        expect(profile.dateOfBirth, DateTime(1998, 4, 2));
        expect(profile.age, isNotNull);
        expect(profile.isComplete, isTrue);
        expect(
          profile.photo,
          startsWith('https://api.test/api/v1/home/profiles/1/photo'),
        );
      },
    );

    test(
      'falls back to the account fields when /home is unavailable',
      () async {
        final transport = _profileTransport(dob: null)
          ..reply('GET', '/home', 500, {'message': 'Boom.'});
        final profile = await ProfileRepository(testApi(transport)).load();
        expect(profile.bio, isEmpty);
        expect(profile.dateOfBirth, isNull);
        expect(profile.isComplete, isFalse);
      },
    );

    test('update sends exactly the fields the backend accepts', () async {
      final transport = FakeTransport()
        ..reply('PATCH', '/home/profile', 200, {'message': 'Profile updated.'});
      await ProfileRepository(testApi(transport)).update(
        dateOfBirth: DateTime(1998, 4, 2),
        city: '  Pune ',
        bio: '   ',
        occupation: ' Designer ',
        interests: ['Music', 'Art'],
      );
      expect(transport.requests.single.method, 'PATCH');
      expect(transport.bodyOf(transport.requests.single), {
        'date_of_birth': '1998-04-02',
        'city': 'Pune',
        'bio': null,
        'occupation': 'Designer',
        'interests': ['Music', 'Art'],
      });
    });

    test('presence and photo status use their endpoints', () async {
      final transport = _profileTransport()
        ..reply('PATCH', '/home/presence', 200, {'online': false});
      final repository = ProfileRepository(testApi(transport));
      expect(await repository.setPresence(false), isFalse);
      expect(
        transport.bodyOf(transport.sent('PATCH', '/home/presence').single),
        {'online': false},
      );
      final status = await repository.photoStatus();
      expect(status.review, PhotoReview.pending);
      expect(status.photo, isNotNull);
    });

    test(
      'photo upload is multipart under profile_image and maps 202 to pending',
      () async {
        final transport = FakeTransport()
          ..reply('POST', '/home/profile/photo', 202, {
            'status': 'pending',
            'message': 'Your photo is waiting for review.',
          });
        final review = await ProfileRepository(testApi(transport)).uploadPhoto(
          ApiUpload.bytes(
            field: 'profile_image',
            filename: 'me.jpg',
            contentType: 'image/jpeg',
            bytes: [1, 2, 3],
          ),
        );
        expect(review, PhotoReview.pending);
        final request = transport.requests.single;
        expect(request.uploads!.single.field, 'profile_image');
        expect(request.uploads!.single.contentType, 'image/jpeg');
        expect(request.body, isNull);

        transport.reply('POST', '/home/profile/photo', 200, {
          'status': 'approved',
          'message': 'Updated.',
        });
        expect(
          await ProfileRepository(testApi(transport)).uploadPhoto(
            ApiUpload.bytes(
              field: 'profile_image',
              filename: 'me.png',
              contentType: 'image/png',
              bytes: [1],
            ),
          ),
          PhotoReview.approved,
        );
      },
    );
  });

  group('providers', () {
    test('save patches then reloads and mirrors the city locally', () async {
      final transport = _profileTransport()
        ..reply('PATCH', '/home/profile', 200, {'message': 'Profile updated.'});
      final container = testContainer(transport, profileType: 'girl');
      addTearDown(container.dispose);
      final sub = container.listen(myProfileProvider, (_, __) {});
      addTearDown(sub.close);
      await container.read(myProfileProvider.future);
      await container
          .read(myProfileProvider.notifier)
          .save(
            dateOfBirth: DateTime(1998, 4, 2),
            city: 'Pune',
            bio: 'Hi',
            occupation: '',
            interests: ['Music'],
          );
      expect(transport.sent('PATCH', '/home/profile'), hasLength(1));
      // /app/auth/me was read again after saving.
      expect(transport.sent('GET', '/app/auth/me'), hasLength(2));
      expect(container.read(demoControllerProvider).city, 'Pune');
    });

    test('field errors from the server reach the caller', () async {
      final transport = _profileTransport()
        ..reply('PATCH', '/home/profile', 422, {
          'message': 'Invalid.',
          'errors': {
            'date_of_birth': ['You must be at least 18.'],
          },
        });
      final container = testContainer(transport, profileType: 'girl');
      addTearDown(container.dispose);
      final sub = container.listen(myProfileProvider, (_, __) {});
      addTearDown(sub.close);
      await container.read(myProfileProvider.future);
      await expectLater(
        container
            .read(myProfileProvider.notifier)
            .save(
              dateOfBirth: DateTime(2015, 1, 1),
              city: 'Pune',
              bio: '',
              occupation: '',
              interests: const [],
            ),
        throwsA(
          isA<CustomerApiException>().having(
            (e) => e.fieldErrors['date_of_birth']?.first,
            'dob',
            'You must be at least 18.',
          ),
        ),
      );
    });

    test('presence toggles optimistically and reverts when refused', () async {
      final transport = _profileTransport()
        ..reply('PATCH', '/home/presence', 200, {'online': false});
      final container = testContainer(transport, profileType: 'girl');
      addTearDown(container.dispose);
      final sub = container.listen(myProfileProvider, (_, __) {});
      addTearDown(sub.close);
      await container.read(myProfileProvider.future);
      final notifier = container.read(myProfileProvider.notifier);
      expect(await notifier.setOnline(false), isNull);
      expect(container.read(myProfileProvider).value!.online, isFalse);

      transport.reply('PATCH', '/home/presence', 403, {
        'message': 'Not allowed.',
      });
      expect(await notifier.setOnline(true), 'Not allowed.');
      expect(container.read(myProfileProvider).value!.online, isFalse);
    });

    test('a photo upload ends in the pending review state', () async {
      final transport = _profileTransport()
        ..reply('POST', '/home/profile/photo', 202, {
          'status': 'pending',
          'message': 'Waiting.',
        });
      final container = testContainer(transport, profileType: 'girl');
      addTearDown(container.dispose);
      final sub = container.listen(profilePhotoProvider, (_, __) {});
      addTearDown(sub.close);
      await container.read(profilePhotoProvider.future);
      final review = await container
          .read(profilePhotoProvider.notifier)
          .upload(
            ApiUpload.bytes(
              field: 'profile_image',
              filename: 'a.jpg',
              contentType: 'image/jpeg',
              bytes: [1],
            ),
          );
      expect(review, PhotoReview.pending);
      final state = container.read(profilePhotoProvider).value!;
      expect(state.review, PhotoReview.pending);
      expect(state.uploading, isFalse);
    });

    test('a refused upload keeps the previous status and rethrows', () async {
      final transport = _profileTransport()
        ..reply('POST', '/home/profile/photo', 422, {
          'message': 'The profile image must be an image.',
          'errors': {
            'profile_image': ['The profile image must be an image.'],
          },
        });
      final container = testContainer(transport, profileType: 'girl');
      addTearDown(container.dispose);
      final sub = container.listen(profilePhotoProvider, (_, __) {});
      addTearDown(sub.close);
      await container.read(profilePhotoProvider.future);
      await expectLater(
        container
            .read(profilePhotoProvider.notifier)
            .upload(
              ApiUpload.bytes(
                field: 'profile_image',
                filename: 'a.txt',
                contentType: 'text/plain',
                bytes: [1],
              ),
            ),
        throwsA(isA<CustomerApiException>()),
      );
      expect(container.read(profilePhotoProvider).value!.uploading, isFalse);
    });
  });

  group('screens', () {
    testWidgets('my profile shows server data and the photo review state', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const MyProfileScreen(),
        _profileTransport(),
        profileType: 'girl',
      );
      expect(find.text('Asha Rao'), findsOneWidget);
      expect(find.textContaining('years · Mumbai'), findsOneWidget);
      expect(find.text('Coffee and mountains.'), findsOneWidget);
      expect(find.text('Architect'), findsOneWidget);
      expect(find.text('Music'), findsOneWidget);
      expect(find.text('Hiking'), findsOneWidget);
      expect(find.text('Photo under review'), findsOneWidget);
      expect(find.text('GIRL ACCOUNT'), findsOneWidget);
      expect(find.textContaining('DEMO'), findsNothing);
      expect(find.textContaining('local prototype'), findsNothing);
    });

    testWidgets('my profile shows an error state with retry', (tester) async {
      final transport = FakeTransport()
        ..reply('GET', '/app/auth/me', 500, {'message': 'Boom.'})
        ..reply('GET', '/home/profile/photo/status', 500, {'message': 'Boom.'});
      await pumpScreen(tester, const MyProfileScreen(), transport);
      expect(find.text('Profile unavailable'), findsOneWidget);
      expect(find.text('Boom.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets(
      'edit profile loads values and saves them with the API fields',
      (tester) async {
        final transport = _profileTransport()
          ..reply('PATCH', '/home/profile', 200, {
            'message': 'Profile updated.',
          });
        await pumpScreen(
          tester,
          const EditProfileScreen(),
          transport,
          profileType: 'girl',
          otherRoutes: {'/my-profile': const Text('profile page')},
        );
        expect(find.text('2 Apr 1998'), findsOneWidget);
        expect(find.text('Mumbai'), findsOneWidget);
        expect(find.text('Architect'), findsOneWidget);
        expect(find.text('Your name cannot be changed here.'), findsOneWidget);
        expect(
          find.text('Under review. It will appear once approved.'),
          findsOneWidget,
        );

        await tester.enterText(
          find.widgetWithText(TextFormField, 'City *'),
          'Pune',
        );
        await tester.ensureVisible(find.text('Art'));
        await tester.tap(find.text('Art'));
        await tester.ensureVisible(find.text('Save changes'));
        await tester.tap(find.text('Save changes'));
        await tester.pumpAndSettle();
        final body = transport.bodyOf(
          transport.sent('PATCH', '/home/profile').single,
        );
        expect(body['city'], 'Pune');
        expect(body['date_of_birth'], '1998-04-02');
        expect(body['bio'], 'Coffee and mountains.');
        expect(body['occupation'], 'Architect');
        expect(body['interests'], containsAll(['Music', 'Hiking', 'Art']));
        expect(find.text('profile page'), findsOneWidget);
      },
    );

    testWidgets(
      'edit profile requires a date of birth and shows server errors',
      (tester) async {
        final transport = _profileTransport(dob: null)
          ..reply('PATCH', '/home/profile', 422, {
            'message': 'Invalid.',
            'errors': {
              'city': ['The city field must be at least 2 characters.'],
            },
          });
        await pumpScreen(tester, const EditProfileScreen(), transport);
        await tester.ensureVisible(find.text('Save changes'));
        await tester.tap(find.text('Save changes'));
        await tester.pump();
        expect(find.text('Please select your date of birth.'), findsOneWidget);
        expect(transport.sent('PATCH', '/home/profile'), isEmpty);
        // The snack bar would cover the buttons below.
        tester
            .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
            .hideCurrentSnackBar();
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.widgetWithText(TextFormField, 'Date of birth *'),
        );
        await tester.tap(find.widgetWithText(TextFormField, 'Date of birth *'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Save changes'));
        await tester.tap(find.text('Save changes'));
        await tester.pumpAndSettle();
        expect(transport.sent('PATCH', '/home/profile'), hasLength(1));
        expect(
          find.text('The city field must be at least 2 characters.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('edit profile shows an error when the profile cannot load', (
      tester,
    ) async {
      final transport = FakeTransport()
        ..reply('GET', '/app/auth/me', 500, {'message': 'Boom.'})
        ..reply('GET', '/home/profile/photo/status', 500, {'message': 'Boom.'});
      await pumpScreen(tester, const EditProfileScreen(), transport);
      expect(find.text('Profile unavailable'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets(
      'setup after registration saves the date of birth, bio and interests',
      (tester) async {
        final transport = _profileTransport(dob: null)
          ..reply('PATCH', '/home/profile', 200, {
            'message': 'Profile updated.',
          });
        await pumpScreen(
          tester,
          const SetupScreen(),
          transport,
          profileType: 'girl',
          otherRoutes: {'/home': const Text('home page')},
        );
        await tester.tap(find.text('Start discovering'));
        await tester.pump();
        expect(find.text('Please select your date of birth.'), findsOneWidget);

        await tester.tap(find.widgetWithText(TextFormField, 'Date of birth *'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'A short introduction'),
          'Hello!',
        );
        await tester.tap(find.text('Travel'));
        await tester.ensureVisible(find.text('Start discovering'));
        await tester.tap(find.text('Start discovering'));
        await tester.pumpAndSettle();
        final body = transport.bodyOf(
          transport.sent('PATCH', '/home/profile').single,
        );
        expect(body['bio'], 'Hello!');
        expect(body['city'], 'Mumbai');
        expect(body['interests'], ['Travel']);
        expect(body['date_of_birth'], isA<String>());
        expect(find.text('home page'), findsOneWidget);
      },
    );
  });
}
