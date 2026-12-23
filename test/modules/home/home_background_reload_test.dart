// Home does not reload on realtime hints while the app is in the background:
// the hint marks the section stale, and one reload per stale section runs
// when the app comes back. In the foreground a hint reloads at once.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_event.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_state.dart';

import '../../fakes/home/home_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late HomeKit home;
  late AppLifecycle lifecycle;
  late HomeBloc bloc;
  var pending = false;

  setUp(() async {
    kit = ModuleTestKit();
    pending = false;
    home = HomeKit(kit);
    lifecycle = AppLifecycle();
    bloc = home.homeBloc(lifecycle: lifecycle, reopenPending: () => pending)
      ..add(const HomeStarted());
    await bloc.stream.firstWhere((s) => s is HomeLoaded);
    await _settle();
  });

  tearDown(() async {
    await bloc.close();
    lifecycle.dispose();
    await home.dispose();
    await kit.dispose();
  });

  int active() => kit.adapter.sent('GET', '/home/active-profiles').length;
  int featured() => kit.adapter.sent('GET', '/spotlight/current').length;
  int profile() => kit.adapter.sent('GET', '/auth/me').length;

  void background() =>
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
  void foreground() =>
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);

  test('a hint in the foreground reloads at once (unchanged)', () async {
    final before = active();
    kit.pushUpdate(['home']);
    await _settle();
    expect(active(), before + 1);
  });

  test(
    'hints in the background reload nothing; coming back reloads once',
    () async {
      final (a, f, p) = (active(), featured(), profile());
      background();
      kit.pushUpdate(['home']);
      kit.pushUpdate(['home', 'explore']);
      kit.pushUpdate(['spotlight']);
      kit.pushUpdate(['profile']);
      await _settle();
      expect((active(), featured(), profile()), (a, f, p), reason: 'held');

      foreground();
      await _settle();
      expect(active(), a + 1, reason: 'many hints, one reload');
      expect(featured(), greaterThan(f));
      expect(profile(), p + 1);

      final (a2, f2, p2) = (active(), featured(), profile());
      background();
      foreground();
      await _settle();
      expect(
        (active(), featured(), profile()),
        (a2, f2, p2),
        reason: 'nothing was stale: no reload on resume',
      );
    },
  );

  test('only the stale section reloads', () async {
    final (a, f) = (active(), featured());
    background();
    kit.pushUpdate(['spotlight']);
    await _settle();
    foreground();
    await _settle();
    expect(active(), a, reason: 'the online strip was not stale');
    expect(featured(), greaterThan(f));
  });

  test('a second resume does not reload again', () async {
    background();
    kit.pushUpdate(['home']);
    await _settle();
    foreground();
    await _settle();
    final after = active();
    foreground();
    background();
    foreground();
    await _settle();
    expect(active(), after);
  });

  test('hints are live again after the resume', () async {
    background();
    foreground();
    await _settle();
    final before = active();
    kit.pushUpdate(['home']);
    await _settle();
    expect(active(), before + 1);
  });

  test('resume after the hub stopped: no reload until the announced '
      'reconnect, then exactly one', () async {
    final (a, p) = (active(), profile());
    background();
    kit.pushUpdate(['home']);
    kit.pushUpdate(['profile']);
    await _settle();
    pending = true; // the hub closed the socket: a reconnect is announced
    foreground();
    await _settle();
    expect((active(), profile()), (a, p), reason: 'the reconnect will do it');

    pending = false;
    kit.socket.reconnectedController.add(null);
    await _settle();
    expect(active(), a + 1, reason: 'one reload, not two');
    expect(profile(), p + 1);
    await _settle();
    expect((active(), profile()), (a + 1, p + 1));
  });

  test('the reconnect never comes: the next hint reloads and clears the '
      'stale mark', () async {
    final a = active();
    background();
    kit.pushUpdate(['home']);
    await _settle();
    pending = true; // the hub closed the socket: a reconnect is announced
    foreground();
    await _settle();
    expect(active(), a);
    kit.pushUpdate(['home']);
    await _settle();
    expect(active(), a + 1);
    // Nothing is stale any more: a later live resume adds nothing.
    pending = false;
    background();
    foreground();
    await _settle();
    expect(active(), a + 1);
  });

  test('realtime that never opened (no reopen pending): a stale section '
      'still reloads once on resume', () async {
    expect(kit.socket.running, isFalse);
    final a = active();
    background();
    kit.pushUpdate(['home']);
    await _settle();
    foreground();
    await _settle();
    expect(active(), a + 1);
  });

  test('closing while in the background is safe', () async {
    background();
    kit.pushUpdate(['home']);
    await bloc.close();
    foreground();
    await _settle();
  });
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 80));
