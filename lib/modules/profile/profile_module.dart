import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/composition/session_hooks.dart';
import '../../core/lifecycle/call_activity.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/push/push_registrar.dart';
import '../../injection_container.dart';
import 'data/datasources/profile_remote_data_source.dart';
import 'data/repositories/profile_repository_impl.dart';
import 'domain/repositories/profile_repository.dart';
import 'domain/usecases/get_my_profile.dart';
import 'domain/usecases/get_profile_photo_status.dart';
import 'domain/usecases/set_communication_settings.dart';
import 'domain/usecases/set_presence.dart';
import 'domain/usecases/update_my_profile.dart';
import 'domain/usecases/upload_profile_photo.dart';
import 'domain/usecases/watch_profile_changes.dart';
import 'domain/usecases/watch_auto_offline.dart';
import 'domain/usecases/watch_presence.dart';
import 'edit_profile/presentation/bloc/edit_profile_bloc.dart';
import 'edit_profile/presentation/bloc/edit_profile_event.dart';
import 'edit_profile/presentation/pages/edit_profile_page.dart';
import 'my_profile/presentation/bloc/my_profile_bloc.dart';
import 'my_profile/presentation/bloc/my_profile_event.dart';
import 'my_profile/presentation/pages/my_profile_page.dart';

/// Profile module: the member's own profile page and the edit page (photo
/// upload with review state).
///
/// Exports for other modules: the use cases [GetMyProfile], [UpdateMyProfile]
/// (the setup page in auth may use it), [SetPresence] (settings, shell), [SetCommunicationSettings] (settings),
/// [GetProfilePhotoStatus], [UploadProfilePhoto] and [WatchProfileChanges].
class ProfileModule extends AppModule {
  const ProfileModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => ProfileRemoteDataSource(sl()))
      ..registerLazySingleton<ProfileRepository>(
        () => ProfileRepositoryImpl(sl(), sl()),
        dispose: (repository) =>
            (repository as ProfileRepositoryImpl).dispose(),
      )
      ..registerLazySingleton(() => GetMyProfile(sl(), sl()))
      ..registerLazySingleton(() => UpdateMyProfile(sl(), sl()))
      ..registerLazySingleton(
        () => SetPresence(
          sl(),
          // The server refuses a girl whose phone cannot ring, so it must have
          // this phone's latest state first.
          beforeOnline: sl<PushRegistrar>().refreshPermission,
          refreshDevice: sl<PushRegistrar>().forcePost,
          callInProgress: () => sl<CallActivity>().isInProgress,
        ),
      )
      ..registerLazySingleton(() => SetCommunicationSettings(sl()))
      ..registerLazySingleton(() => GetProfilePhotoStatus(sl()))
      ..registerLazySingleton(() => UploadProfilePhoto(sl()))
      ..registerLazySingleton(() => WatchProfileChanges(sl()))
      ..registerLazySingleton(() => WatchPresence(sl()))
      ..registerLazySingleton(() => WatchAutoOffline(sl()))
      ..registerFactory(
        () => MyProfileBloc(
          getMyProfile: sl(),
          getPhotoStatus: sl(),
          getRatings: sl(),
          setPresence: sl(),
          signOut: sl(),
          watchChanges: sl(),
          watchPresence: sl(),
          watchCallActivity: sl(),
          callInProgress: () => sl<CallActivity>().isInProgress,
          callInProgressChanges: sl<CallActivity>().changes,
        ),
      )
      ..registerFactory(
        () => EditProfileBloc(
          getMyProfile: sl(),
          getPhotoStatus: sl(),
          updateMyProfile: sl(),
          uploadPhoto: sl(),
        ),
      );
  }

  // A new session never joins a request the previous member started (its end
  // hook may still be queued behind other modules).
  @override
  Future<void> onSessionStarted(SessionContext session) => onSessionEnded();

  @override
  Future<void> onSessionEnded() async {
    final repository = sl<ProfileRepository>();
    if (repository is ProfileRepositoryImpl) repository.sessionEnded();
  }

  @override
  List<RouteBase> shellRoutes() => [
    GoRoute(
      path: AppRoutes.myProfile,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<MyProfileBloc>()..add(const MyProfileStarted()),
        child: const MyProfilePage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.editProfile,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<EditProfileBloc>()..add(const EditProfileStarted()),
        child: const EditProfilePage(),
      ),
    ),
  ];
}
