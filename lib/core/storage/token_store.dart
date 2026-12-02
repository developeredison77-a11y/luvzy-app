import 'secure_storage_service.dart';

/// Persists the API bearer token. Abstracted so tests never touch the
/// keychain.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

/// [TokenStore] in secure storage under
/// [SecureStorageService.apiTokenKey].
class SecureTokenStore implements TokenStore {
  const SecureTokenStore(this._storage);

  final SecureStorageService _storage;

  @override
  Future<String?> read() => _storage.read(SecureStorageService.apiTokenKey);

  @override
  Future<void> write(String token) =>
      _storage.write(SecureStorageService.apiTokenKey, token);

  @override
  Future<void> delete() => _storage.delete(SecureStorageService.apiTokenKey);
}
