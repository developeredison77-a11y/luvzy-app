// Ports of the ProfileRepository tests of test/profile_test.dart (5
// scenarios) onto the profile module's use cases and repository.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/media/upload_limits.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/auth/domain/entities/communication_settings.dart';
import 'package:luvzy_app/modules/profile/domain/entities/profile_photo.dart';
import 'package:luvzy_app/modules/profile/domain/entities/profile_update.dart';
import 'package:luvzy_app/modules/profile/domain/entities/stale_communication_settings.dart';

import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late ProfileKit profile;
  late Directory temp;

  setUp(() {
    kit = ModuleTestKit();
    profile = ProfileKit(kit);
    temp = Directory.systemTemp.createTempSync('luvzy_profile_test');
  });

  tearDown(() async {
    await profile.dispose();
    await kit.dispose();
    temp.deleteSync(recursive: true);
  });

  ProfilePhotoFile photo(String name, {List<int> bytes = const [1, 2, 3]}) {
    final file = File('${temp.path}/$name')..writeAsBytesSync(bytes);
    return ProfilePhotoFile(
      path: file.path,
      filename: name,
      length: bytes.length,
    );
  }

  group('GetMyProfile', () {
    test(
      'merges /auth/me with the /home profile and re-roots the photo',
      () async {
        profileRoutes(kit);
        final me = await profile.getMyProfile();
        expect(me.name, 'Asha Rao');
        expect(me.role, 'girl');
        expect(me.isGirl, isTrue);
        expect(me.city, 'Mumbai');
        expect(me.bio, 'Coffee and mountains.');
        expect(me.occupation, 'Architect');
        expect(me.interests, ['Music', 'Hiking']);
        expect(me.dateOfBirth, DateTime(1998, 4, 2));
        expect(me.age, isNotNull);
        expect(me.isComplete, isTrue);
        expect(me.online, isTrue);
        expect(
          me.photoUrl,
          startsWith('https://api.test/api/v1/home/profiles/1/photo'),
        );
      },
    );

    test(
      'falls back to the account fields when /home is unavailable',
      () async {
        profileRoutes(kit, dob: null);
        kit.adapter.reply('GET', '/home', 500, {'message': 'Boom.'});
        final me = await profile.getMyProfile();
        expect(me.bio, isEmpty);
        expect(me.dateOfBirth, isNull);
        expect(me.isComplete, isFalse);
      },
    );

    test('reports the presence /home says', () async {
      profileRoutes(kit);
      kit.adapter.reply('GET', '/home', 200, homeJson(online: false));
      expect((await profile.getMyProfile()).online, isFalse);
    });

    test('a failing account read fails the whole load', () async {
      profileRoutes(kit);
      kit.adapter.reply('GET', '/auth/me', 500, {'message': 'Boom.'});
      await expectLater(
        profile.getMyProfile(),
        throwsA(
          isA<Failure>().having((f) => f.serverMessage, 'message', 'Boom.'),
        ),
      );
    });
  });

  group('ProfileRepository', () {
    test('update sends exactly the fields the backend accepts', () async {
      kit.adapter.reply('PATCH', '/home/profile', 200, {
        'message': 'Profile updated.',
      });
      await profile.repository.update(
        ProfileUpdate(
          dateOfBirth: DateTime(1998, 4, 2),
          city: '  Pune ',
          bio: '   ',
          occupation: ' Designer ',
          interests: const ['Music', 'Art'],
        ),
      );
      final request = kit.adapter.requests.single;
      expect(request.method, 'PATCH');
      expect(request.json, {
        'date_of_birth': '1998-04-02',
        'city': 'Pune',
        'bio': null,
        'occupation': 'Designer',
        'interests': ['Music', 'Art'],
      });
    });

    test('presence and photo status use their endpoints', () async {
      profileRoutes(kit);
      kit.adapter.reply('PATCH', '/home/presence', 200, {'online': false});
      expect(await profile.repository.setPresence(false), isFalse);
      expect(kit.adapter.sent('PATCH', '/home/presence').single.json, {
        'online': false,
      });
      final status = await profile.repository.photoStatus();
      expect(status.review, PhotoReview.pending);
      expect(status.photoUrl, isNotNull);
    });

    test('a rejected photo carries the reviewer reason', () async {
      kit.adapter.reply('GET', '/home/profile/photo/status', 200, {
        ...photoStatusJson(status: 'rejected'),
        'reason': 'Face not visible.',
      });
      final status = await profile.repository.photoStatus();
      expect(status.review, PhotoReview.rejected);
      expect(status.reason, 'Face not visible.');
    });

    test(
      'photo upload is multipart under profile_image and maps 202 to pending',
      () async {
        kit.adapter.reply('POST', '/home/profile/photo', 202, {
          'status': 'pending',
          'message': 'Your photo is waiting for review.',
        });
        final review = await profile.repository.uploadPhoto(photo('me.jpg'));
        expect(review, PhotoReview.pending);
        final request = kit.adapter.requests.single;
        expect(request.form!.files.single.key, 'profile_image');
        expect(
          request.form!.files.single.value.contentType.toString(),
          'image/jpeg',
        );
        expect(request.body, isNull);

        kit.adapter.reply('POST', '/home/profile/photo', 200, {
          'status': 'approved',
          'message': 'Updated.',
        });
        expect(
          await profile.repository.uploadPhoto(photo('me.png')),
          PhotoReview.approved,
        );
      },
    );

    test(
      'a photo that vanished from disk fails as a storage failure',
      () async {
        final gone = ProfilePhotoFile(
          path: '${temp.path}/missing.jpg',
          filename: 'missing.jpg',
          length: 3,
        );
        await expectLater(
          profile.repository.uploadPhoto(gone),
          throwsA(
            isA<Failure>().having((f) => f.kind, 'kind', FailureKind.storage),
          ),
        );
        expect(kit.adapter.requests, isEmpty);
      },
    );

    test('photo status reads the published upload limits', () async {
      kit.adapter.reply(
        'GET',
        '/home/profile/photo/status',
        200,
        photoStatusJson(uploadLimits: uploadLimitsJson()),
      );
      final limits = (await profile.repository.photoStatus()).uploadLimits;
      expect(limits.maxImageBytes, 10 * 1024 * 1024);
      expect(limits.allowsImageExtension('heic'), isTrue);
      expect(limits.allowsImageExtension('gif'), isTrue);
      expect(limits.imageFormatLabel, 'JPG, PNG, WebP, GIF or HEIC');
    });

    test('photo status without upload_limits uses today\'s formats', () async {
      profileRoutes(kit);
      final limits = (await profile.repository.photoStatus()).uploadLimits;
      expect(limits, UploadLimits.fallback);
      expect(limits.maxImageBytes, isNull);
      expect(limits.imageFormatLabel, 'JPG, PNG or WebP');
    });

    test('a photo exceeds only a limit the server stated', () {
      const photo = ProfilePhotoFile(
        path: 'a',
        filename: 'a.jpg',
        length: 6 * 1024 * 1024,
      );
      expect(photo.exceeds(null), isFalse);
      expect(photo.exceeds(6 * 1024 * 1024), isFalse);
      expect(photo.exceeds(6 * 1024 * 1024 - 1), isTrue);
    });
  });

  group('SetCommunicationSettings', () {
    Map<String, Object?> flags(bool v, bool a, bool c) => {
      'video_call_enabled': v,
      'audio_call_enabled': a,
      'chat_enabled': c,
    };

    test('sends the loaded values as expected', () async {
      kit.adapter.reply('PATCH', '/home/communication', 200, {
        'communication': flags(false, true, true),
      });
      final saved = await profile.repository.setCommunication(
        const CommunicationSettings(videoCall: false),
        expected: const CommunicationSettings(),
      );
      expect(saved, const CommunicationSettings(videoCall: false));
      expect(kit.adapter.sent('PATCH', '/home/communication').single.json, {
        ...flags(false, true, true),
        'expected': flags(true, true, true),
      });
    });

    test('without expected the body is unchanged', () async {
      kit.adapter.reply('PATCH', '/home/communication', 200, {
        'communication': flags(true, true, false),
      });
      await profile.repository.setCommunication(
        const CommunicationSettings(chat: false),
      );
      expect(
        kit.adapter.sent('PATCH', '/home/communication').single.json,
        flags(true, true, false),
      );
    });

    test('409 stale_settings carries the current settings', () async {
      kit.adapter.reply('PATCH', '/home/communication', 409, {
        'message': 'Changed elsewhere.',
        'code': 'stale_settings',
        'changed': false,
        'toast': {'type': 'warning', 'message': 'x'},
        'communication': flags(true, false, true),
      });
      await expectLater(
        profile.repository.setCommunication(
          const CommunicationSettings(chat: false),
          expected: const CommunicationSettings(),
        ),
        throwsA(
          isA<StaleCommunicationSettings>()
              .having(
                (e) => e.current,
                'current',
                const CommunicationSettings(audioCall: false),
              )
              .having((e) => e.serverMessage, 'message', 'Changed elsewhere.')
              .having((e) => e.kind, 'kind', FailureKind.conflict),
        ),
      );
    });

    test('another 409 stays a plain conflict failure', () async {
      kit.adapter.reply('PATCH', '/home/communication', 409, {
        'message': 'Nope.',
      });
      await expectLater(
        profile.repository.setCommunication(const CommunicationSettings()),
        throwsA(
          isA<Failure>()
              .having((e) => e is StaleCommunicationSettings, 'stale', false)
              .having((e) => e.kind, 'kind', FailureKind.conflict),
        ),
      );
    });
  });
}
