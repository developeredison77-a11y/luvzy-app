// Shell start-up: the badges and the balance never wait on the profile, and
// `GET /home` is read for girls only.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_bloc.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_event.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/profile/profile_kit.dart';
import '../../fakes/shell/shell_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late ShellKit shell;
  late ShellBloc bloc;

  void setUpShell(String role) {
    kit = ModuleTestKit();
    shell = ShellKit(kit, role: role);
    bloc = shell.bloc();
    addTearDown(() async {
      await bloc.close();
      await shell.dispose();
      await kit.dispose();
    });
  }

  /// Holds `GET /auth/me` until the returned completer is completed.
  Completer<FakeResponse> holdAccount() {
    final gate = Completer<FakeResponse>();
    kit.adapter.on('GET', '/auth/me', (_) => gate.future);
    addTearDown(() {
      if (!gate.isCompleted) gate.complete(FakeResponse.json(500, {}));
    });
    return gate;
  }

  FakeResponse account(String role) =>
      FakeResponse.json(200, accountJson(role: role));

  test('a boy: badges and balance start while /auth/me is pending, '
      'and /home is never read', () async {
    setUpShell('boy');
    final gate = holdAccount();
    final badges = bloc.stream.firstWhere(
      (s) => s is ShellInitial && s.unreadNotifications == 2,
    );
    bloc.add(const ShellStarted(roleHint: 'boy'));
    await badges;
    // The profile is still unresolved, yet every other part was requested.
    expect(gate.isCompleted, isFalse);
    expect(kit.adapter.sent('GET', '/auth/me'), hasLength(1));
    expect(kit.adapter.sent('GET', '/notifications'), hasLength(1));
    expect(kit.adapter.sent('GET', '/chat/unread-count'), hasLength(1));
    expect(kit.adapter.sent('GET', '/wallet'), hasLength(1));

    final ready = bloc.stream.firstWhere(
      (s) => s is ShellReady && s.balance == 610 && s.unreadChats == 3,
    );
    gate.complete(account('boy'));
    final state = await ready as ShellReady;
    expect(state.role, 'boy');
    expect(state.online, isTrue);
    expect(kit.adapter.sent('GET', '/home'), isEmpty);
  });

  test('a boy without a role hint loads the balance after the profile, '
      'still without /home', () async {
    setUpShell('boy');
    final ready = bloc.stream.firstWhere(
      (s) => s is ShellReady && s.balance == 610,
    );
    bloc.add(const ShellStarted());
    await ready;
    expect(kit.adapter.sent('GET', '/wallet'), hasLength(1));
    expect(kit.adapter.sent('GET', '/home'), isEmpty);
  });

  test('a girl: /home is read beside the account, for her presence', () async {
    setUpShell('girl');
    shell.online = false;
    final gate = holdAccount();
    final badges = bloc.stream.firstWhere(
      (s) => s is ShellInitial && s.unreadNotifications == 2,
    );
    bloc.add(const ShellStarted(roleHint: 'girl'));
    await badges;
    // /home does not wait for /auth/me.
    expect(kit.adapter.sent('GET', '/home'), hasLength(1));
    expect(kit.adapter.sent('GET', '/wallet'), isEmpty);

    final ready = bloc.stream.firstWhere((s) => s is ShellReady);
    gate.complete(account('girl'));
    final state = await ready as ShellReady;
    expect(state.role, 'girl');
    expect(state.online, isFalse);
    expect(state.balance, isNull);
    expect(kit.adapter.sent('GET', '/wallet'), isEmpty);
  });

  test('a girl without a role hint still gets her presence', () async {
    setUpShell('girl');
    shell.online = false;
    final ready = bloc.stream.firstWhere((s) => s is ShellReady);
    bloc.add(const ShellStarted());
    final state = await ready as ShellReady;
    expect(state.online, isFalse);
    expect(kit.adapter.sent('GET', '/home'), hasLength(1));
  });

  test('a boy profile refresh reloads the account without /home', () async {
    setUpShell('boy');
    final ready = bloc.stream.firstWhere((s) => s is ShellReady);
    bloc.add(const ShellStarted(roleHint: 'boy'));
    await ready;
    kit.pushUpdate(['profile']);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(kit.adapter.sent('GET', '/home'), isEmpty);
  });
}
