// What each platform reports becomes the rows of the permissions page, and
// the once-per-sign-in memory.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/notification_permission/data/datasources/app_permission_source.dart';
import 'package:luvzy_app/modules/notification_permission/data/datasources/notification_prompt_store.dart';
import 'package:luvzy_app/modules/notification_permission/data/repositories/app_permissions_repository_impl.dart';
import 'package:luvzy_app/modules/notification_permission/domain/entities/app_permission.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../fakes/core/memory_secure_storage.dart';

class _Source implements AppPermissionSource {
  final runtime = <AppPermission, PermissionStatus>{};
  DeviceAccess access = const DeviceAccess(androidSdk: 34);
  bool failing = false;
  final requested = <AppPermission>[];
  int appSettings = 0;
  int pipSettings = 0;

  @override
  Future<PermissionStatus> status(AppPermission permission) async {
    if (failing) throw StateError('plugin');
    return runtime[permission] ?? PermissionStatus.granted;
  }

  @override
  Future<PermissionStatus> request(AppPermission permission) async {
    if (failing) throw StateError('plugin');
    requested.add(permission);
    return runtime[permission] = PermissionStatus.granted;
  }

  @override
  Future<DeviceAccess> deviceAccess() async => access;

  @override
  Future<void> openAppSettingsPage() async => appSettings++;

  @override
  Future<void> openPictureInPictureSettings() async => pipSettings++;
}

void main() {
  late _Source source;
  late MemorySecureStorage storage;
  late AppPermissionsRepositoryImpl repository;

  setUp(() {
    source = _Source();
    storage = MemorySecureStorage();
    repository = AppPermissionsRepositoryImpl(
      source,
      NotificationPromptStore(storage),
    );
  });

  test('everything on: nothing is missing', () async {
    final statuses = await repository.statuses();
    expect(statuses.values.where((status) => status.isMissing), isEmpty);
  });

  test('maps denied and permanently denied', () async {
    source.runtime[AppPermission.camera] = PermissionStatus.denied;
    source.runtime[AppPermission.microphone] =
        PermissionStatus.permanentlyDenied;
    final statuses = await repository.statuses();
    expect(statuses[AppPermission.camera], AppPermissionStatus.denied);
    expect(
      statuses[AppPermission.microphone],
      AppPermissionStatus.permanentlyDenied,
    );
  });

  test('nearby devices only exist on Android 12+', () async {
    source.runtime[AppPermission.nearbyDevices] = PermissionStatus.denied;
    source.access = const DeviceAccess(androidSdk: 30);
    expect(
      (await repository.statuses())[AppPermission.nearbyDevices],
      AppPermissionStatus.notApplicable,
    );
    source.access = const DeviceAccess(androidSdk: 31);
    expect(
      (await repository.statuses())[AppPermission.nearbyDevices],
      AppPermissionStatus.denied,
    );
    source.access = DeviceAccess.none; // iOS
    expect(
      (await repository.statuses())[AppPermission.nearbyDevices],
      AppPermissionStatus.notApplicable,
    );
  });

  test(
    'Picture-in-picture: off only when available and switched off',
    () async {
      source.access = const DeviceAccess(
        androidSdk: 34,
        pictureInPictureAvailable: true,
        pictureInPictureEnabled: false,
      );
      expect(
        (await repository.statuses())[AppPermission.pictureInPicture],
        AppPermissionStatus.denied,
      );
      source.access = const DeviceAccess(
        androidSdk: 34,
        pictureInPictureAvailable: true,
      );
      expect(
        (await repository.statuses())[AppPermission.pictureInPicture],
        AppPermissionStatus.granted,
      );
      source.access = const DeviceAccess(
        androidSdk: 34,
        pictureInPictureEnabled: false,
      );
      expect(
        (await repository.statuses())[AppPermission.pictureInPicture],
        AppPermissionStatus.notApplicable,
        reason: 'no PiP on this device: never listed',
      );
    },
  );

  test(
    'notifications off on Android below 13 can only be fixed in settings',
    () async {
      source.runtime[AppPermission.notifications] = PermissionStatus.denied;
      source.access = const DeviceAccess(androidSdk: 32);
      expect(
        (await repository.statuses())[AppPermission.notifications],
        AppPermissionStatus.permanentlyDenied,
      );
      source.access = const DeviceAccess(androidSdk: 33);
      expect(
        (await repository.statuses())[AppPermission.notifications],
        AppPermissionStatus.denied,
      );
      source.access = DeviceAccess.none; // iOS: the system prompt exists
      expect(
        (await repository.statuses())[AppPermission.notifications],
        AppPermissionStatus.denied,
      );
    },
  );

  test('a failing plugin is never a reason to nag', () async {
    source.failing = true;
    final statuses = await repository.statuses();
    expect(statuses.values.where((status) => status.isMissing), isEmpty);
    expect(
      await repository.request(AppPermission.camera),
      AppPermissionStatus.denied,
    );
  });

  test(
    'requesting notifications remembers that the system was asked',
    () async {
      await repository.request(AppPermission.notifications);
      expect(
        storage.values.keys,
        contains(NotificationPromptStore.requestedKey),
      );
      expect(source.requested, [AppPermission.notifications]);
    },
  );

  test(
    'Picture-in-picture opens its own settings, others the app page',
    () async {
      await repository.openSettings(AppPermission.pictureInPicture);
      await repository.openSettings(AppPermission.camera);
      expect(source.pipSettings, 1);
      expect(source.appSettings, 1);
    },
  );

  test('a session is claimed once; a new one claims again', () async {
    expect(await repository.claimPromptSession('a'), isTrue);
    expect(await repository.claimPromptSession('a'), isFalse);
    expect(await repository.claimPromptSession('b'), isTrue);
    expect(storage.values[NotificationPromptStore.promptedSessionKey], 'b');
  });

  test('unreadable storage never opens the page', () async {
    storage.failing = true;
    expect(await repository.claimPromptSession('a'), isFalse);
  });
}
