// The Calls page log does not reload on realtime hints (or a finished call)
// while the app is in the background: it marks the log stale and reloads the
// head once when the app comes back, only if something changed meanwhile.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_bloc.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_event.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_state.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';

import '../../fakes/calls/call_harness.dart';

void main() {
  late CallHarness h;
  late AppLifecycle lifecycle;
  late CallsBloc bloc;
  var pending = false;

  setUp(() async {
    h = CallHarness();
    pending = false;
    lifecycle = AppLifecycle();
    await h.hub.start(userId: 1, role: 'boy', membersChannel: false);
    h.api.reply('GET', '/calls', 200, {
      'data': [callJson(id: 1, status: 'ended', duration: 30)],
      'meta': {'current_page': 1, 'last_page': 1},
    });
    bloc = callsBlocFor(
      h.repository,
      lifecycle: lifecycle,
      reopenPending: () => pending,
    )
      ..add(const CallsStarted());
    await bloc.stream.firstWhere(
      (s) => s is CallsLoaded && s.history is CallsSectionReady,
    );
    await _settle();
  });

  tearDown(() async {
    await bloc.close();
    lifecycle.dispose();
    await h.dispose();
  });

  int loads() => h.api.sent('GET', '/calls').length;

  void background() =>
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
  void foreground() =>
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);

  test('a hint in the foreground reloads at once (unchanged)', () async {
    final before = loads();
    h.serverChanged();
    await _settle();
    expect(loads(), before + 1);
  });

  test(
    'hints in the background reload nothing; coming back reloads once',
    () async {
      final before = loads();
      background();
      h.serverChanged();
      h.serverChanged();
      await _settle();
      h.serverChanged();
      await _settle();
      expect(loads(), before, reason: 'held in the background');
      foreground();
      await _settle();
      expect(loads(), before + 1, reason: 'one reload for all the hints');
    },
  );

  test('a call that finished in the background counts as a change', () async {
    final before = loads();
    background();
    h.repository.reportActivity(const CallFinished());
    await _settle();
    expect(loads(), before);
    foreground();
    await _settle();
    expect(loads(), before + 1);
  });

  test('no hint, no reload on resume', () async {
    final before = loads();
    background();
    await _settle();
    foreground();
    background();
    foreground();
    await _settle();
    expect(loads(), before);
  });

  test('a second resume does not reload again; hints are live again', () async {
    final before = loads();
    background();
    h.serverChanged();
    await _settle();
    foreground();
    await _settle();
    expect(loads(), before + 1);
    foreground();
    background();
    foreground();
    await _settle();
    expect(loads(), before + 1);
    h.serverChanged();
    await _settle();
    expect(loads(), before + 2);
  });

  test('resume after the hub stopped: no reload until the announced '
      'reconnect, then exactly one', () async {
    final before = loads();
    background();
    h.serverChanged();
    await _settle();
    pending = true; // the hub closed the socket: a reconnect is announced
    foreground();
    await _settle();
    expect(loads(), before, reason: 'the reconnect will do it');
    pending = false;
    h.reverb.reconnectedController.add(null);
    await _settle();
    expect(loads(), before + 1, reason: 'one reload, not two');
    await _settle();
    expect(loads(), before + 1);
  });

  test('the reconnect never comes: the next hint reloads and clears the '
      'stale mark', () async {
    final before = loads();
    background();
    h.serverChanged();
    await _settle();
    pending = true; // the hub closed the socket: a reconnect is announced
    foreground();
    await _settle();
    expect(loads(), before);
    h.serverChanged();
    await _settle();
    expect(loads(), before + 1);
    pending = false;
    background();
    foreground();
    await _settle();
    expect(loads(), before + 1);
  });

  test('realtime that never opened (no reopen pending): a stale log '
      'still reloads once on resume', () async {
    h.reverb.running = false;
    final before = loads();
    background();
    h.serverChanged();
    await _settle();
    foreground();
    await _settle();
    expect(loads(), before + 1);
  });

  test('closing while in the background is safe', () async {
    final before = loads();
    background();
    h.serverChanged();
    await bloc.close();
    foreground();
    await _settle();
    expect(loads(), before);
  });
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 900));
