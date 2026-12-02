import 'package:luvzy_app/core/storage/token_store.dart';

/// [TokenStore] in memory; tests read and set [token] directly.
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.token]);

  String? token;
  int deletes = 0;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async => token = value;

  @override
  Future<void> delete() async {
    deletes++;
    token = null;
  }
}
