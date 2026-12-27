import 'dart:async';

import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/modules/auth/data/datasources/auth_remote_data_source.dart';
import 'package:luvzy_app/modules/auth/data/datasources/session_id_store.dart';
import 'package:luvzy_app/modules/auth/data/repositories/auth_repository_impl.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/get_current_account.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/refresh_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_activity.dart';
import 'package:luvzy_app/modules/ratings/data/datasources/ratings_remote_data_source.dart';
import 'package:luvzy_app/modules/ratings/data/repositories/ratings_repository_impl.dart';
import 'package:luvzy_app/modules/ratings/domain/usecases/get_host_ratings.dart';
import 'package:luvzy_app/modules/profile/data/datasources/profile_remote_data_source.dart';
import 'package:luvzy_app/modules/profile/data/repositories/profile_repository_impl.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/get_my_profile.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/get_profile_photo_status.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/set_presence.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/update_my_profile.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/upload_profile_photo.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/watch_presence.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/watch_profile_changes.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/bloc/edit_profile_bloc.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/bloc/my_profile_bloc.dart';

import '../core/memory_secure_storage.dart';
import '../support/module_test_kit.dart';

/// A call-activity source the test can push into, standing in for the calls
/// module's `WatchCallActivity`.
class ScriptedCallActivity implements WatchCallActivity {
  final controller = StreamController<CallActivity>.broadcast();

  @override
  Stream<CallActivity> call() => controller.stream;

  Future<void> close() => controller.close();
}

/// The profile module wired over [kit]'s fake API and realtime hub, with
/// the real auth repository for the account fields.
class ProfileKit {
  ProfileKit(this.kit) {
    auth = AuthRepositoryImpl(
      remote: AuthRemoteDataSource(kit.api),
      realtime: kit.hub,
      sessionIds: SessionIdStore(MemorySecureStorage()),
    );
    repository = ProfileRepositoryImpl(
      ProfileRemoteDataSource(kit.api),
      kit.hub,
    );
    getMyProfile = GetMyProfile(repository, GetCurrentAccount(auth));
    updateMyProfile = UpdateMyProfile(repository, RefreshSession(auth));
  }

  final ModuleTestKit kit;
  late final AuthRepositoryImpl auth;
  late final ProfileRepositoryImpl repository;
  late final GetMyProfile getMyProfile;
  late final UpdateMyProfile updateMyProfile;
  final callActivity = ScriptedCallActivity();

  MediaAuth get mediaAuth => MediaAuth(kit.api);

  MyProfileBloc myProfileBloc({
    bool Function()? callInProgress,
    Stream<bool>? callInProgressChanges,
  }) => MyProfileBloc(
    getMyProfile: getMyProfile,
    getPhotoStatus: GetProfilePhotoStatus(repository),
    getRatings: GetHostRatings(
      RatingsRepositoryImpl(RatingsRemoteDataSource(kit.api), kit.hub),
    ),
    setPresence: SetPresence(repository),
    signOut: SignOut(auth),
    watchChanges: WatchProfileChanges(repository),
    watchPresence: WatchPresence(repository),
    watchCallActivity: callActivity,
    callInProgress: callInProgress,
    callInProgressChanges: callInProgressChanges,
  );

  EditProfileBloc editProfileBloc() => EditProfileBloc(
    getMyProfile: getMyProfile,
    getPhotoStatus: GetProfilePhotoStatus(repository),
    updateMyProfile: updateMyProfile,
    uploadPhoto: UploadProfilePhoto(repository),
  );

  Future<void> dispose() async {
    await callActivity.close();
    await auth.dispose();
  }
}

Map<String, Object?> accountJson({
  String? dob = '1998-04-02',
  String city = 'Mumbai',
  String role = 'girl',
}) => {
  'user': {
    'id': 1,
    'name': 'Asha Rao',
    'email': null,
    'profile_type': role,
    'date_of_birth': dob,
    'city': city,
    'photo': 'http://localhost/api/v1/home/profiles/1/photo',
    'notifications_enabled': true,
  },
};

Map<String, Object?> homeJson({bool online = true}) => {
  'profile': {
    'id': 1,
    'name': 'Asha Rao',
    'bio': 'Coffee and mountains.',
    'work': 'Architect',
    'interests': ['Music', 'Hiking'],
    'online': online,
  },
};

Map<String, Object?> photoStatusJson({
  String status = 'pending',
  Map<String, Object?>? uploadLimits,
}) => {
  'status': status,
  'reason': null,
  'submitted_at': '2026-11-19T10:00:00+00:00',
  'reviewed_at': null,
  'photo': 'http://localhost/api/v1/home/profiles/1/photo',
  if (uploadLimits != null) 'upload_limits': uploadLimits,
};

/// The `upload_limits` object a current server publishes.
Map<String, Object?> uploadLimitsJson({
  int maxImageBytes = 10 * 1024 * 1024,
  bool heic = true,
}) => {
  'max_image_bytes': maxImageBytes,
  'max_video_bytes': 40 * 1024 * 1024,
  'max_video_seconds': 60,
  'image_types': [
    'image/jpeg',
    'image/png',
    'image/webp',
    'image/gif',
    if (heic) ...['image/heic', 'image/heif'],
  ],
  'image_extensions': [
    'jpg',
    'jpeg',
    'png',
    'webp',
    'gif',
    if (heic) ...['heic', 'heif'],
  ],
  'video_types': ['video/mp4', 'video/webm'],
  'video_extensions': ['mp4', 'webm'],
};

/// Routes of a signed-in girl with a profile whose photo is under review.
void profileRoutes(
  ModuleTestKit kit, {
  String? dob = '1998-04-02',
  String role = 'girl',
  Map<String, Object?>? uploadLimits,
}) {
  kit.adapter
    ..reply('GET', '/auth/me', 200, accountJson(dob: dob, role: role))
    ..reply('GET', '/home', 200, homeJson())
    ..reply(
      'GET',
      '/home/profile/photo/status',
      200,
      photoStatusJson(uploadLimits: uploadLimits),
    );
}
