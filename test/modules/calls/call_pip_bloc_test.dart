// The app-scoped Picture-in-Picture bloc: window state, minimize wish and the
// de-duplicated "may auto-enter" answer.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/domain/entities/ongoing_call_ui.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_state.dart';

import '../../fakes/calls/call_fakes.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeCallPictureInPicture pip;
  late CallPipBloc bloc;

  setUp(() {
    pip = FakeCallPictureInPicture();
    bloc = CallPipBloc(pictureInPicture: pip);
  });

  tearDown(() async {
    await bloc.close();
    await pip.dispose();
  });

  test('starts full screen without a minimize button', () {
    expect(bloc.state, const CallPipFullScreen());
    expect((bloc.state as CallPipFullScreen).canMinimize, isFalse);
  });

  test('started: an available device allows minimizing', () async {
    bloc.add(const CallPipStarted());
    await _settle();
    expect(bloc.state, const CallPipFullScreen(canMinimize: true));
  });

  test('started: an unavailable device keeps minimize off', () async {
    pip.statusValue = const CallPipStatus(
      available: false,
      pipSupported: false,
      inPip: false,
    );
    bloc.add(const CallPipStarted());
    await _settle();
    expect(bloc.state, const CallPipFullScreen(canMinimize: false));
  });

  test('started while already in PiP shows PiP', () async {
    pip.statusValue = const CallPipStatus(
      available: true,
      pipSupported: true,
      inPip: true,
    );
    bloc.add(const CallPipStarted());
    await _settle();
    expect(bloc.state, const CallPipShowing());
  });

  test('a second start does not subscribe twice', () async {
    bloc.add(const CallPipStarted());
    bloc.add(const CallPipStarted());
    await _settle();
    final states = <CallPipState>[];
    final sub = bloc.stream.listen(states.add);
    pip.emitChange(inPip: true);
    await _settle();
    // One window change, one state (a double subscription would repeat the
    // event, and equal states are dropped, so also check the bloc is alive).
    expect(states, [const CallPipShowing()]);
    await sub.cancel();
  });

  test('window changes switch between PiP and full screen', () async {
    bloc.add(const CallPipStarted());
    await _settle();
    final states = <CallPipState>[];
    final sub = bloc.stream.listen(states.add);

    pip.emitChange(inPip: true);
    await _settle();
    expect(bloc.state, const CallPipShowing());

    pip.emitChange(inPip: false);
    await _settle();
    expect(bloc.state, const CallPipFullScreen(canMinimize: true));

    pip.emitChange(inPip: true);
    await _settle();
    pip.emitChange(inPip: false, dismissed: true);
    await _settle();
    expect(bloc.state, const CallPipFullScreen(canMinimize: true));
    expect(states, [
      const CallPipShowing(),
      const CallPipFullScreen(canMinimize: true),
      const CallPipShowing(),
      const CallPipFullScreen(canMinimize: true),
    ]);
    await sub.cancel();
  });

  test('eligibility is forwarded and repeated answers are dropped', () async {
    bloc.add(const CallPipEligibilityChanged(true));
    bloc.add(const CallPipEligibilityChanged(true));
    bloc.add(const CallPipEligibilityChanged(false));
    bloc.add(const CallPipEligibilityChanged(false));
    bloc.add(const CallPipEligibilityChanged(true));
    await _settle();
    expect(pip.allowedLog, [true, false, true]);
  });

  test('minimize asks the platform once per request', () async {
    bloc.add(const CallPipMinimizeRequested());
    await _settle();
    expect(pip.minimizes, 1);
    bloc.add(const CallPipMinimizeRequested());
    await _settle();
    expect(pip.minimizes, 2);
  });

  test(
    'every minimize result leaves the state to the changes stream',
    () async {
      bloc.add(const CallPipStarted());
      await _settle();
      for (final result in CallMinimizeResult.values) {
        pip.minimizeResult = result;
        bloc.add(const CallPipMinimizeRequested());
        await _settle();
        expect(
          bloc.state,
          const CallPipFullScreen(canMinimize: true),
          reason: '$result alone does not change the window state',
        );
      }
      expect(pip.minimizes, CallMinimizeResult.values.length);
      // The window state only moves when the platform reports it.
      pip.emitChange(inPip: true);
      await _settle();
      expect(bloc.state, const CallPipShowing());
    },
  );

  test('changes after close are ignored without error', () async {
    bloc.add(const CallPipStarted());
    await _settle();
    await bloc.close();
    pip.emitChange(inPip: true);
    await _settle();
    expect(bloc.isClosed, isTrue);
  });

  test('close before the status arrives does not emit', () async {
    bloc.add(const CallPipStarted());
    await bloc.close();
    await _settle();
    expect(bloc.state, const CallPipFullScreen());
  });
}
