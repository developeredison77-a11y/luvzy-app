import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/call_alerts/presentation/bloc/call_alerts_bloc.dart';
import 'package:luvzy_app/modules/calls/call_alerts/presentation/bloc/call_alerts_event.dart';
import 'package:luvzy_app/modules/calls/call_alerts/presentation/widgets/call_alerts_banner.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_alerts.dart';

import '../../../fakes/calls/call_alerts_fakes.dart';
import '../../../fakes/calls/call_fakes.dart';
import '../../../fakes/calls/call_harness.dart';
import '../../../helpers/pump_app.dart';

final _en = appText;

const _off = CallAlertsReadiness(notifications: false, fullScreen: true);
const _noLockScreen = CallAlertsReadiness(
  notifications: true,
  fullScreen: false,
);

final _banner = find.byKey(const ValueKey('call-alerts-banner'));
final _action = find.byKey(const ValueKey('call-alerts-action'));

Future<CallAlertsRig> _pump(
  WidgetTester tester, {
  required CallAlertsReadiness readiness,
  String role = 'girl',
  bool autoPrompted = true,
}) async {
  final harness = CallHarness(adapter: GatedHttpAdapter(), role: role);
  final rig = CallAlertsRig(harness.repository)
    ..systemUi.readinessNow = readiness
    ..preferences.autoPrompted = autoPrompted;
  addTearDown(() async {
    await rig.bloc.close();
    await harness.dispose();
  });
  rig.bloc.add(const CallAlertsStarted());
  await pumpApp(
    tester,
    const CallAlertsBanner(),
    providers: [BlocProvider<CallAlertsBloc>.value(value: rig.bloc)],
  );
  await tester.pumpAndSettle();
  return rig;
}

void main() {
  testWidgets('hidden when alerts work', (tester) async {
    await _pump(tester, readiness: CallAlertsReadiness.ready);
    expect(_banner, findsNothing);
  });

  testWidgets('hidden for a boy even with notifications off', (tester) async {
    await _pump(tester, readiness: _off, role: 'boy');
    expect(_banner, findsNothing);
  });

  testWidgets('notifications off: message, then explanation, then prompt', (
    tester,
  ) async {
    final rig = await _pump(tester, readiness: _off);
    expect(_banner, findsOneWidget);
    expect(find.text(_en.callsAlertsNotificationsMessage), findsOneWidget);

    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(find.text(_en.callsAlertsExplainTitle), findsOneWidget);
    expect(rig.permission.requests, 0);

    await tester.tap(find.byKey(const ValueKey('call-alerts-continue')));
    await tester.pumpAndSettle();
    expect(rig.permission.requests, 1);
    expect(find.text(_en.callsAlertsExplainTitle), findsNothing);
    expect(_banner, findsNothing);
  });

  testWidgets('first open explains unasked, once', (tester) async {
    final rig = await _pump(tester, readiness: _off, autoPrompted: false);
    expect(find.text(_en.callsAlertsExplainTitle), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('call-alerts-later')));
    await tester.pumpAndSettle();
    expect(find.text(_en.callsAlertsExplainTitle), findsNothing);
    expect(_banner, findsOneWidget);
    expect(rig.permission.requests, 0);
  });

  testWidgets('full-screen off: its message and the settings link', (
    tester,
  ) async {
    final rig = await _pump(tester, readiness: _noLockScreen);
    expect(find.text(_en.callsAlertsFullScreenMessage), findsOneWidget);

    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(rig.systemUi.openedSettings, [CallAlertsSetting.fullScreen]);
  });

  testWidgets('hides after the app resumes with alerts ready', (tester) async {
    final rig = await _pump(tester, readiness: _noLockScreen);
    expect(_banner, findsOneWidget);

    rig.systemUi.readinessNow = CallAlertsReadiness.ready;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(_banner, findsNothing);
  });

  testWidgets('battery advice: message, settings link, dismiss', (
    tester,
  ) async {
    final rig = await _pump(
      tester,
      readiness: const CallAlertsReadiness(
        notifications: true,
        fullScreen: true,
        batteryOptimized: true,
      ),
    );
    expect(find.text(_en.callsAlertsBatteryMessage), findsOneWidget);

    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(rig.systemUi.openedSettings, [CallAlertsSetting.battery]);

    await tester.tap(find.byKey(const ValueKey('call-alerts-dismiss')));
    await tester.pumpAndSettle();
    expect(_banner, findsNothing);
    expect(rig.preferences.batteryDismissed, isTrue);
  });

  testWidgets('no dismiss button on the required banners', (tester) async {
    await _pump(tester, readiness: _noLockScreen);
    expect(find.byKey(const ValueKey('call-alerts-dismiss')), findsNothing);
  });
}
