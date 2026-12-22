import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/call_alerts/presentation/bloc/call_alerts_event.dart';
import 'package:luvzy_app/modules/calls/call_alerts/presentation/bloc/call_alerts_state.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_alerts.dart';

import '../../../fakes/calls/call_alerts_fakes.dart';
import '../../../fakes/calls/call_harness.dart';
import '../../../fakes/calls/call_fakes.dart';

const _off = CallAlertsReadiness(notifications: false, fullScreen: true);
const _noLockScreen = CallAlertsReadiness(
  notifications: true,
  fullScreen: false,
);

const _optimized = CallAlertsReadiness(
  notifications: true,
  fullScreen: true,
  batteryOptimized: true,
);

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late CallHarness harness;
  late CallAlertsRig rig;

  void start({String role = 'girl'}) {
    harness = CallHarness(adapter: GatedHttpAdapter(), role: role);
    rig = CallAlertsRig(harness.repository);
    addTearDown(() async {
      await rig.bloc.close();
      await harness.dispose();
    });
  }

  test('girl with working alerts: no banner, nothing asked', () async {
    start();
    rig.bloc.add(const CallAlertsStarted());
    await _settle();
    expect(rig.bloc.state, const CallAlertsReady());
    expect(rig.permission.requests, 0);
    expect(rig.preferences.autoPrompted, isFalse);
  });

  test('boy never sees the banner or an explanation', () async {
    start(role: 'boy');
    rig.systemUi.readinessNow = _off;
    rig.bloc
      ..add(const CallAlertsStarted())
      ..add(const CallAlertsResumed())
      ..add(const CallAlertsEnableRequested());
    await _settle();
    expect(rig.bloc.state, const CallAlertsInitial());
    expect(rig.permission.requests, 0);
    expect(rig.systemUi.openedSettings, isEmpty);
    expect(rig.preferences.autoPrompted, isFalse);
  });

  test(
    'first open with notifications off explains, once per install',
    () async {
      start();
      rig.systemUi.readinessNow = _off;
      rig.bloc.add(const CallAlertsStarted());
      await _settle();
      expect(rig.bloc.state, const CallAlertsExplaining());
      expect(rig.permission.requests, 0);

      rig.bloc.add(const CallAlertsExplanationDismissed());
      await _settle();
      expect(rig.bloc.state, const CallAlertsNotificationsOff());

      // A second open (new bloc, same install) does not explain again.
      final again = CallAlertsRig(harness.repository)
        ..preferences.autoPrompted = true;
      again.systemUi.readinessNow = _off;
      again.bloc.add(const CallAlertsStarted());
      await _settle();
      expect(again.bloc.state, const CallAlertsNotificationsOff());
      await again.bloc.close();
    },
  );

  test('continue on the explanation shows the system prompt', () async {
    start();
    rig.systemUi.readinessNow = _off;
    rig.bloc.add(const CallAlertsStarted());
    await _settle();
    rig.bloc.add(const CallAlertsExplanationAccepted());
    await _settle();
    expect(rig.permission.requests, 1);
    expect(rig.preferences.wasExplained, isTrue);
    expect(rig.bloc.state, const CallAlertsReady());
    expect(rig.systemUi.openedSettings, isEmpty);
  });

  test('tap after an unexplained dismissal explains again', () async {
    start();
    rig.preferences.autoPrompted = true;
    rig.systemUi.readinessNow = _off;
    rig.bloc.add(const CallAlertsStarted());
    await _settle();
    rig.bloc.add(const CallAlertsEnableRequested());
    await _settle();
    expect(rig.bloc.state, const CallAlertsExplaining());
    expect(rig.permission.requests, 0);
  });

  test('prompt denied once: banner stays, next tap asks again', () async {
    start();
    rig.preferences
      ..autoPrompted = true
      ..wasExplained = true;
    rig.systemUi.readinessNow = _off;
    rig.permission.result = CallAlertsPermissionResult.denied;
    rig.bloc.add(const CallAlertsStarted());
    await _settle();
    rig.bloc.add(const CallAlertsEnableRequested());
    await _settle();
    expect(rig.permission.requests, 1);
    expect(rig.bloc.state, const CallAlertsNotificationsOff());
    expect(rig.systemUi.openedSettings, isEmpty);
  });

  test('permanently denied opens the notification settings', () async {
    start();
    rig.preferences
      ..autoPrompted = true
      ..wasExplained = true;
    rig.systemUi.readinessNow = _off;
    rig.permission.result = CallAlertsPermissionResult.permanentlyDenied;
    rig.bloc.add(const CallAlertsStarted());
    await _settle();
    rig.bloc.add(const CallAlertsEnableRequested());
    await _settle();
    expect(rig.systemUi.openedSettings, [CallAlertsSetting.notifications]);
    expect(rig.bloc.state, const CallAlertsNotificationsOff());
  });

  test('full-screen off shows its banner and opens that setting', () async {
    start();
    rig.systemUi.readinessNow = _noLockScreen;
    rig.bloc.add(const CallAlertsStarted());
    await _settle();
    expect(rig.bloc.state, const CallAlertsFullScreenOff());
    expect(rig.preferences.autoPrompted, isFalse);

    rig.bloc.add(const CallAlertsEnableRequested());
    await _settle();
    expect(rig.systemUi.openedSettings, [CallAlertsSetting.fullScreen]);
    expect(rig.permission.requests, 0);
  });

  test('resume re-checks and clears the banner once ready', () async {
    start();
    rig.preferences.autoPrompted = true;
    rig.systemUi.readinessNow = _off;
    rig.bloc.add(const CallAlertsStarted());
    await _settle();
    expect(rig.bloc.state, const CallAlertsNotificationsOff());

    rig.systemUi.readinessNow = _noLockScreen;
    rig.bloc.add(const CallAlertsResumed());
    await _settle();
    expect(rig.bloc.state, const CallAlertsFullScreenOff());

    rig.systemUi.readinessNow = CallAlertsReadiness.ready;
    rig.bloc.add(const CallAlertsResumed());
    await _settle();
    expect(rig.bloc.state, const CallAlertsReady());
  });

  group('battery advice', () {
    test('is shown last, only when everything required works', () async {
      start();
      rig.systemUi.readinessNow = _optimized;
      rig.bloc.add(const CallAlertsStarted());
      await _settle();
      expect(rig.bloc.state, const CallAlertsBatteryAdvice());

      rig.systemUi.readinessNow = const CallAlertsReadiness(
        notifications: true,
        fullScreen: false,
        batteryOptimized: true,
      );
      rig.bloc.add(const CallAlertsResumed());
      await _settle();
      expect(rig.bloc.state, const CallAlertsFullScreenOff());
    });

    test('restricted background use also shows it', () async {
      start();
      rig.systemUi.readinessNow = const CallAlertsReadiness(
        notifications: true,
        fullScreen: true,
        backgroundRestricted: true,
      );
      rig.bloc.add(const CallAlertsStarted());
      await _settle();
      expect(rig.bloc.state, const CallAlertsBatteryAdvice());
    });

    test(
      'unknown, Battery Saver and Samsung alone never show a banner',
      () async {
        start();
        rig.systemUi.readinessNow = const CallAlertsReadiness(
          notifications: true,
          fullScreen: true,
          powerSaveMode: true,
          manufacturer: 'samsung',
        );
        rig.bloc.add(const CallAlertsStarted());
        await _settle();
        expect(rig.bloc.state, const CallAlertsReady());
        expect(rig.systemUi.readinessNow.isReady, isTrue);
      },
    );

    test('battery fields never make the readiness not ready', () {
      const readiness = CallAlertsReadiness(
        notifications: true,
        fullScreen: true,
        batteryOptimized: true,
        backgroundRestricted: true,
        powerSaveMode: true,
      );
      expect(readiness.isReady, isTrue);
    });

    test('the button opens the battery settings', () async {
      start();
      rig.systemUi.readinessNow = _optimized;
      rig.bloc.add(const CallAlertsStarted());
      await _settle();
      rig.bloc.add(const CallAlertsEnableRequested());
      await _settle();
      expect(rig.systemUi.openedSettings, [CallAlertsSetting.battery]);
      expect(rig.permission.requests, 0);
    });

    test('dismissing hides it and it stays closed after a resume', () async {
      start();
      rig.systemUi.readinessNow = _optimized;
      rig.bloc.add(const CallAlertsStarted());
      await _settle();
      rig.bloc.add(const CallAlertsAdviceDismissed());
      await _settle();
      expect(rig.bloc.state, const CallAlertsReady());
      expect(rig.preferences.batteryDismissed, isTrue);

      rig.bloc.add(const CallAlertsResumed());
      await _settle();
      expect(rig.bloc.state, const CallAlertsReady());
    });

    test('a boy never gets it', () async {
      start(role: 'boy');
      rig.systemUi.readinessNow = _optimized;
      rig.bloc.add(const CallAlertsStarted());
      await _settle();
      expect(rig.bloc.state, const CallAlertsInitial());
    });
  });
}
