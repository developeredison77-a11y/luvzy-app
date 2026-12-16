import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/chat/data/datasources/chat_remote_data_source.dart';
import 'package:luvzy_app/modules/chat/data/repositories/chat_repository_impl.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late ChatRepositoryImpl repository;

  setUp(() {
    kit = ModuleTestKit();
    repository = ChatRepositoryImpl(
      remote: ChatRemoteDataSource(kit.api),
      realtime: kit.hub,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await kit.dispose();
  });

  test('unreadCount shares one request, then fetches again', () async {
    final gate = Completer<void>();
    kit.adapter.on('GET', '/chat/unread-count', (_) async {
      await gate.future;
      return FakeResponse.json(200, {'unread_count': 3});
    });
    final first = repository.unreadCount();
    final second = repository.unreadCount();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    gate.complete();
    expect(await Future.wait([first, second]), [3, 3]);
    expect(kit.adapter.sent('GET', '/chat/unread-count'), hasLength(1));
    await repository.unreadCount();
    expect(kit.adapter.sent('GET', '/chat/unread-count'), hasLength(2));
  });

  test('unreadCount clears the shared request after an error', () async {
    kit.adapter.reply('GET', '/chat/unread-count', 500, {'message': 'x'});
    await expectLater(repository.unreadCount(), throwsA(anything));
    kit.adapter.reply('GET', '/chat/unread-count', 200, {'unread_count': 1});
    expect(await repository.unreadCount(), 1);
  });

  void stubUnread(Completer<void> gate) {
    var calls = 0;
    kit.adapter.on('GET', '/chat/unread-count', (_) async {
      if (++calls == 1) {
        await gate.future;
        return FakeResponse.json(200, {'unread_count': 5});
      }
      return FakeResponse.json(200, {'unread_count': 0});
    });
  }

  test('markRead while a request runs: the next call fetches anew', () async {
    kit.adapter.reply('PATCH', '/chat/conversations/9/read', 200, {
      'read_count': 5,
    });
    final gate = Completer<void>();
    stubUnread(gate);
    final stale = repository.unreadCount();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await repository.markRead(9);
    expect(await repository.unreadCount(), 0);
    expect(kit.adapter.sent('GET', '/chat/unread-count'), hasLength(2));
    gate.complete();
    expect(await stale, 5);
  });

  test(
    'a chat hint while a request runs: the next call fetches anew',
    () async {
      final gate = Completer<void>();
      stubUnread(gate);
      final stale = repository.unreadCount();
      final done = Completer<int>();
      final subscription = repository.watchChanges().listen(
        (_) async => done.complete(await repository.unreadCount()),
      );
      addTearDown(subscription.cancel);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      kit.pushUpdate(['chat']);
      expect(await done.future.timeout(const Duration(seconds: 2)), 0);
      expect(kit.adapter.sent('GET', '/chat/unread-count'), hasLength(2));
      gate.complete();
      await stale;
    },
  );

  test(
    'session end while a request runs: the next call fetches anew',
    () async {
      final gate = Completer<void>();
      stubUnread(gate);
      final stale = repository.unreadCount();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      repository.sessionEnded();
      expect(await repository.unreadCount(), 0);
      expect(kit.adapter.sent('GET', '/chat/unread-count'), hasLength(2));
      gate.complete();
      await stale;
    },
  );
}
