// Ports of the save and photo-upload provider tests of test/profile_test.dart
// onto the edit-profile bloc, plus validation and photo state tests.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/validation/validators.dart';
import 'package:luvzy_app/modules/profile/domain/entities/profile_photo.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/bloc/edit_profile_bloc.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/bloc/edit_profile_event.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/bloc/edit_profile_state.dart';

import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';

Future<void> _pause([int ms = 30]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late ModuleTestKit kit;
  late ProfileKit profile;
  late EditProfileBloc bloc;
  late Directory temp;

  setUp(() {
    kit = ModuleTestKit();
    profile = ProfileKit(kit);
    bloc = profile.editProfileBloc();
    temp = Directory.systemTemp.createTempSync('luvzy_edit_test');
  });

  tearDown(() async {
    await bloc.close();
    await profile.dispose();
    await kit.dispose();
    temp.deleteSync(recursive: true);
  });

  Future<EditProfileReady> ready() async {
    bloc.add(const EditProfileStarted());
    return await bloc.stream.firstWhere((s) => s is EditProfileReady)
        as EditProfileReady;
  }

  ProfilePhotoFile photo(String name) {
    final file = File('${temp.path}/$name')..writeAsBytesSync([1, 2, 3]);
    return ProfilePhotoFile(path: file.path, filename: name, length: 3);
  }

  /// A small file on disk that claims to be [length] bytes.
  ProfilePhotoFile sizedPhoto(String name, int length) {
    final file = File('${temp.path}/$name')..writeAsBytesSync([1, 2, 3]);
    return ProfilePhotoFile(path: file.path, filename: name, length: length);
  }

  EditProfileSubmitted submit({
    DateTime? dob,
    String city = 'Pune',
    List<String> interests = const ['Music'],
  }) => EditProfileSubmitted(
    dateOfBirth: dob ?? DateTime(1998, 4, 2),
    city: city,
    bio: 'Hi',
    occupation: '',
    interests: interests,
  );

  test('loads the profile and the photo state', () async {
    profileRoutes(kit);
    final state = await ready();
    expect(state.profile.city, 'Mumbai');
    expect(state.photo.review, PhotoReview.pending);
  });

  test('a failed load shows the failure and Retry loads again', () async {
    kit.adapter
      ..reply('GET', '/auth/me', 500, {'message': 'Boom.'})
      ..reply('GET', '/home', 200, homeJson())
      ..reply('GET', '/home/profile/photo/status', 500, {'message': 'Boom.'});
    bloc.add(const EditProfileStarted());
    await bloc.stream.firstWhere((s) => s is EditProfileLoadFailed);
    profileRoutes(kit);
    bloc.add(const EditProfileRetried());
    await bloc.stream.firstWhere((s) => s is EditProfileReady);
  });

  test(
    'save patches, lets the session re-read the account and finishes',
    () async {
      profileRoutes(kit);
      kit.adapter.reply('PATCH', '/home/profile', 200, {
        'message': 'Profile updated.',
      });
      await ready();
      bloc.add(submit());
      await bloc.stream.firstWhere((s) => s is EditProfileSaved);
      expect(kit.adapter.sent('PATCH', '/home/profile'), hasLength(1));
      expect(kit.adapter.sent('PATCH', '/home/profile').single.json, {
        'date_of_birth': '1998-04-02',
        'city': 'Pune',
        'bio': 'Hi',
        'occupation': null,
        'interests': ['Music'],
      });
      // /auth/me: once for the load, again after saving.
      expect(kit.adapter.sent('GET', '/auth/me'), hasLength(2));
    },
  );

  test('a save is not sent twice while one is running', () async {
    profileRoutes(kit);
    kit.adapter.reply('PATCH', '/home/profile', 200, {'message': 'ok'});
    await ready();
    bloc
      ..add(submit())
      ..add(submit());
    await bloc.stream.firstWhere((s) => s is EditProfileSaved);
    expect(kit.adapter.sent('PATCH', '/home/profile'), hasLength(1));
  });

  test(
    'the date of birth and city are checked before anything is sent',
    () async {
      profileRoutes(kit, dob: null);
      await ready();
      bloc.add(
        const EditProfileSubmitted(
          dateOfBirth: null,
          city: 'M',
          bio: '',
          occupation: '',
          interests: [],
        ),
      );
      final invalid =
          await bloc.stream.firstWhere((s) => s is EditProfileInvalid)
              as EditProfileInvalid;
      expect(invalid.dateOfBirthError, DateOfBirthError.required);
      expect(invalid.cityInvalid, isTrue);

      bloc.add(submit(dob: DateTime(DateTime.now().year - 10), city: '1234'));
      final minor =
          await bloc.stream.firstWhere(
                (s) =>
                    s is EditProfileInvalid &&
                    s.dateOfBirthError == DateOfBirthError.tooYoung,
              )
              as EditProfileInvalid;
      expect(minor.cityInvalid, isTrue);
      expect(kit.adapter.sent('PATCH', '/home/profile'), isEmpty);
    },
  );

  test('field errors from the server reach the page', () async {
    profileRoutes(kit);
    kit.adapter.reply('PATCH', '/home/profile', 422, {
      'message': 'Invalid.',
      'errors': {
        'date_of_birth': ['You must be at least 18.'],
      },
    });
    await ready();
    bloc.add(submit());
    final failed =
        await bloc.stream.firstWhere((s) => s is EditProfileSaveFailed)
            as EditProfileSaveFailed;
    expect(
      failed.fieldErrors['date_of_birth']?.first,
      'You must be at least 18.',
    );
    expect(failed.failure.kind, FailureKind.validation);
    expect(failed.saving, isFalse);
  });

  test('a photo upload ends in the pending review state', () async {
    profileRoutes(kit);
    kit.adapter.reply('POST', '/home/profile/photo', 202, {
      'status': 'pending',
      'message': 'Waiting.',
    });
    await ready();
    final states = <EditProfileState>[];
    final sub = bloc.stream.listen(states.add);
    bloc.add(EditProfilePhotoPicked(photo('a.jpg')));
    final done =
        await bloc.stream.firstWhere((s) => s is EditProfilePhotoUploaded)
            as EditProfilePhotoUploaded;
    await sub.cancel();
    expect(states.first, isA<EditProfileReady>());
    expect((states.first as EditProfileReady).photoUploading, isTrue);
    expect(done.review, PhotoReview.pending);
    expect(done.photo.review, PhotoReview.pending);
    expect(done.photoUploading, isFalse);
    // Status and profile were read again after the upload.
    expect(kit.adapter.sent('GET', '/home/profile/photo/status'), hasLength(2));
  });

  test(
    'a refused upload keeps the previous status and reports the failure',
    () async {
      profileRoutes(kit);
      kit.adapter.reply('POST', '/home/profile/photo', 422, {
        'message': 'The profile image must be an image.',
        'errors': {
          'profile_image': ['The profile image must be an image.'],
        },
      });
      await ready();
      bloc.add(EditProfilePhotoPicked(photo('a.jpg')));
      final failed =
          await bloc.stream.firstWhere((s) => s is EditProfilePhotoFailed)
              as EditProfilePhotoFailed;
      expect(failed.tooLarge, isFalse);
      expect(failed.failure?.fieldErrors['profile_image'], isNotEmpty);
      expect(failed.photoUploading, isFalse);
      expect(failed.photo.review, PhotoReview.pending);
    },
  );

  Future<EditProfilePhotoFailed> pickRefused(ProfilePhotoFile file) async {
    await ready();
    bloc.add(EditProfilePhotoPicked(file));
    final failed =
        await bloc.stream.firstWhere((s) => s is EditProfilePhotoFailed)
            as EditProfilePhotoFailed;
    await _pause();
    expect(kit.adapter.sent('POST', '/home/profile/photo'), isEmpty);
    return failed;
  }

  test('a photo over the server limit is refused without a request', () async {
    profileRoutes(
      kit,
      uploadLimits: uploadLimitsJson(maxImageBytes: 6 * 1024 * 1024),
    );
    final failed = await pickRefused(
      const ProfilePhotoFile(
        path: 'x',
        filename: 'x.jpg',
        length: 6 * 1024 * 1024 + 1,
      ),
    );
    expect(failed.tooLarge, isTrue);
    expect(failed.limit, 6 * 1024 * 1024);
  });

  test('a 9 MB photo is uploaded when the server allows 10 MB', () async {
    profileRoutes(kit, uploadLimits: uploadLimitsJson());
    kit.adapter.reply('POST', '/home/profile/photo', 202, {
      'status': 'pending',
      'message': 'Waiting.',
    });
    await ready();
    bloc.add(EditProfilePhotoPicked(sizedPhoto('x.jpg', 9 * 1024 * 1024)));
    final done =
        await bloc.stream.firstWhere((s) => s is EditProfilePhotoUploaded)
            as EditProfilePhotoUploaded;
    // The published limits survive the status refresh after the upload.
    expect(done.photo.uploadLimits.maxImageBytes, 10 * 1024 * 1024);
  });

  test(
    'a type the server does not list is refused without a request',
    () async {
      profileRoutes(kit, uploadLimits: uploadLimitsJson(heic: false));
      final failed = await pickRefused(
        const ProfilePhotoFile(path: 'x', filename: 'x.heic', length: 10),
      );
      expect(failed.unsupportedType, isTrue);
      expect(failed.tooLarge, isFalse);
    },
  );

  test(
    'without upload_limits there is no size check, only today\'s types',
    () async {
      profileRoutes(kit);
      kit.adapter.reply('POST', '/home/profile/photo', 202, {
        'status': 'pending',
        'message': 'Waiting.',
      });
      await ready();
      bloc.add(EditProfilePhotoPicked(sizedPhoto('x.jpg', 50 * 1024 * 1024)));
      await bloc.stream.firstWhere((s) => s is EditProfilePhotoUploaded);
    },
  );

  test('a failed photo status load falls back to today\'s limits', () async {
    profileRoutes(kit);
    kit.adapter.reply('GET', '/home/profile/photo/status', 500, {
      'message': 'down',
    });
    final failed = await pickRefused(
      const ProfilePhotoFile(path: 'x', filename: 'x.gif', length: 10),
    );
    expect(failed.unsupportedType, isTrue);
  });
}
