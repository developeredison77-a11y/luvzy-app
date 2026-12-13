import 'package:luvzy_app/core/storage/secure_storage_service.dart';

/// [SecureStorageService] in memory, so tests never touch the keychain.
/// Set [failing] to make every call throw.
class MemorySecureStorage extends SecureStorageService {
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

  @override
  Future<void> delete(String key) async {
    if (failing) throw StateError('storage');
    values.remove(key);
  }
}
