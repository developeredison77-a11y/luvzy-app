// The sign-in id: new at every sign-in, kept across restarts, gone at
// sign-out.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/auth/data/datasources/session_id_store.dart';

import '../../fakes/core/memory_secure_storage.dart';

void main() {
  late MemorySecureStorage storage;
  late SessionIdStore store;

  setUp(() {
    storage = MemorySecureStorage();
    store = SessionIdStore(storage);
  });

  test('no id before any sign-in', () async {
    expect(await store.read(), isNull);
  });

  test('every sign-in gets a new id that persists', () async {
    await store.begin();
    final first = await store.read();
    expect(first, isNotNull);
    expect(await SessionIdStore(storage).read(), first, reason: 'restart');

    await store.begin();
    expect(await store.read(), isNot(first));
  });

  test('sign-out forgets the id', () async {
    await store.begin();
    await store.clear();
    expect(await store.read(), isNull);
  });

  test('unreadable storage reads as no id and never throws', () async {
    storage.failing = true;
    await store.begin();
    await store.clear();
    expect(await store.read(), isNull);
  });
}
