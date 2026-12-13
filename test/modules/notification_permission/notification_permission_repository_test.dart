// The permission mapping and the "already asked" memory.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/storage/secure_storage_service.dart';
import 'package:luvzy_app/modules/notification_permission/data/datasources/notification_permission_source.dart';
import 'package:luvzy_app/modules/notification_permission/data/datasources/notification_prompt_store.dart';
import 'package:luvzy_app/modules/notification_permission/data/repositories/notification_permission_repository_impl.dart';
import 'package:luvzy_app/modules/notification_permission/domain/entities/notification_permission_status.dart';
import 'package:permission_handler/permission_handler.dart';

class _MemoryStorage extends SecureStorageService {
  final values = <String, String>{};
  bool failing = false;

  @override
  Future<String?> read(String key) async {
    if (failing) throw StateError('storage');
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    if (failing) throw StateError('storage');
    values[key] = value;
  }
}

class _Source implements NotificationPermissionSource {
  PermissionStatus current = PermissionStatus.denied;
  PermissionStatus onRequest = PermissionStatus.granted;
  bool fails = false;
  int settings = 0;

  @override
  Future<PermissionStatus> status() async {
    if (fails) throw StateError('plugin');
    return current;
  }

  @override
  Future<PermissionStatus> request() async {
    if (fails) throw StateError('plugin');
    current = onRequest;
    return current;
  }

  @override
  Future<void> openSettings() async => settings++;
}

void main() {
  late _Source source;
  late _MemoryStorage storage;
  late NotificationPermissionRepositoryImpl repository;

  setUp(() {
    source = _Source();
    storage = _MemoryStorage();
    repository = NotificationPermissionRepositoryImpl(
      source,
      NotificationPromptStore(storage),
    );
  });

  test('denied before any request reads as not determined (unknown)', () async {
    expect(
      await repository.status(),
      NotificationPermissionStatus.notDetermined,
    );
    expect(NotificationPermissionStatus.notDetermined.wireValue, 'unknown');
  });

  test('denied after a request reads as denied', () async {
    source.onRequest = PermissionStatus.denied;
    expect(await repository.request(), NotificationPermissionStatus.denied);
    expect(await repository.status(), NotificationPermissionStatus.denied);
    expect(NotificationPermissionStatus.denied.wireValue, 'denied');
  });

  test('granted, limited and provisional read as granted', () async {
    for (final status in [
      PermissionStatus.granted,
      PermissionStatus.limited,
      PermissionStatus.provisional,
    ]) {
      source.current = status;
      expect(await repository.status(), NotificationPermissionStatus.granted);
    }
    expect(NotificationPermissionStatus.granted.wireValue, 'granted');
  });

  test(
    'permanently denied and restricted read as permanently denied',
    () async {
      source.current = PermissionStatus.permanentlyDenied;
      expect(
        await repository.status(),
        NotificationPermissionStatus.permanentlyDenied,
      );
      source.current = PermissionStatus.restricted;
      expect(
        await repository.status(),
        NotificationPermissionStatus.permanentlyDenied,
      );
      expect(
        NotificationPermissionStatus.permanentlyDenied.wireValue,
        'denied',
      );
    },
  );

  test('a failing plugin reads as denied and never throws', () async {
    source.fails = true;
    expect(await repository.status(), NotificationPermissionStatus.denied);
    expect(await repository.request(), NotificationPermissionStatus.denied);
  });

  test('opening the settings goes to the platform', () async {
    await repository.openSettings();
    expect(source.settings, 1);
  });
}
