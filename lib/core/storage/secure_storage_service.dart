import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The app's only on-device key/value store (Keychain / Android Keystore).
///
/// Uses the default [FlutterSecureStorage] options, exactly as earlier app
/// versions did, so an upgrade keeps the member signed in.
class SecureStorageService {
  SecureStorageService({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  /// Bearer token key; unchanged from earlier versions.
  static const apiTokenKey = 'luvzy_customer_api_token';

  final FlutterSecureStorage _storage;

  Future<String?> read(String key) => _storage.read(key: key);

  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  Future<void> delete(String key) => _storage.delete(key: key);
}
