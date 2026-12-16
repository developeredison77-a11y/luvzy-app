import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late ProfileKit profile;

  setUp(() {
    kit = ModuleTestKit();
    profile = ProfileKit(kit);
    addTearDown(() async {
      await profile.dispose();
      await kit.dispose();
    });
  });

  test('the account and the details load in parallel', () async {
    final account = Completer<FakeResponse>();
    kit.adapter
      ..on('GET', '/auth/me', (_) => account.future)
      ..reply('GET', '/home', 200, homeJson());
    final future = profile.getMyProfile();
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (kit.adapter.sent('GET', '/home').isEmpty &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    // /home was requested while /auth/me is still pending.
    expect(kit.adapter.sent('GET', '/home'), hasLength(1));
    account.complete(FakeResponse.json(200, accountJson()));
    final result = await future;
    expect(result.bio, 'Coffee and mountains.');
  });

  test('details: false skips /home', () async {
    kit.adapter.reply('GET', '/auth/me', 200, accountJson());
    final result = await profile.getMyProfile(details: false);
    expect(result.name, 'Asha Rao');
    expect(result.bio, '');
    expect(result.online, isTrue);
    expect(kit.adapter.sent('GET', '/home'), isEmpty);
  });
}
