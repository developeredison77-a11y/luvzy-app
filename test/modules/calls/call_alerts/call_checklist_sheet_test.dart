import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/call_alerts/presentation/widgets/call_alerts_sheet.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_alerts.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_call_alerts_readiness.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/open_call_alerts_settings.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/request_call_alerts_permission.dart';

import '../../../fakes/calls/call_fakes.dart';
import '../../../helpers/pump_app.dart';

final _en = appText;

Finder _row(String name) => find.byKey(ValueKey('call-checklist-$name'));

Future<FakeIncomingCallSystemUi> _open(
  WidgetTester tester,
  CallAlertsReadiness readiness,
) async {
  final systemUi = FakeIncomingCallSystemUi()..readinessNow = readiness;
  final permission = FakeCallAlertsPermission(systemUi);
  await pumpApp(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => showCallChecklistSheet(
          context,
          getReadiness: GetCallAlertsReadiness(systemUi),
          openSettings: OpenCallAlertsSettings(systemUi),
          requestPermission: RequestCallAlertsPermission(permission),
        ),
        child: const Text('open'),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return systemUi;
}

void main() {
  testWidgets('all fine: notifications ok, no advice, honest footer', (
    tester,
  ) async {
    await _open(tester, CallAlertsReadiness.ready);
    expect(find.text(_en.callsChecklistTitle), findsOneWidget);
    expect(_row('notifications'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(_row('full-screen'), findsNothing);
    expect(_row('battery'), findsNothing);
    expect(_row('power-save'), findsNothing);
    expect(_row('samsung'), findsNothing);
    expect(find.text(_en.callsChecklistMayMiss), findsOneWidget);
    expect(find.textContaining('guarantee'), findsNothing);
  });

  testWidgets('notifications off: Allow asks for the permission', (
    tester,
  ) async {
    final systemUi = await _open(
      tester,
      const CallAlertsReadiness(notifications: false, fullScreen: true),
    );
    expect(find.text(_en.callsChecklistAllow), findsOneWidget);
    await tester.tap(find.text(_en.callsChecklistAllow));
    await tester.pumpAndSettle();
    // The fake grants it: the row turns done and no settings page opens.
    expect(systemUi.readinessNow.notifications, isTrue);
    expect(systemUi.openedSettings, isEmpty);
    expect(find.text(_en.callsChecklistAllow), findsNothing);
  });

  testWidgets('full screen row only when it is off', (tester) async {
    final systemUi = await _open(
      tester,
      const CallAlertsReadiness(notifications: true, fullScreen: false),
    );
    expect(_row('full-screen'), findsOneWidget);
    await tester.tap(find.text(_en.callsChecklistAllow));
    await tester.pumpAndSettle();
    expect(systemUi.openedSettings, [CallAlertsSetting.fullScreen]);
  });

  testWidgets('battery, Battery Saver and Samsung advice', (tester) async {
    final systemUi = await _open(
      tester,
      const CallAlertsReadiness(
        notifications: true,
        fullScreen: true,
        batteryOptimized: true,
        powerSaveMode: true,
        manufacturer: 'samsung',
      ),
    );
    expect(_row('battery'), findsOneWidget);
    expect(_row('power-save'), findsOneWidget);
    expect(_row('samsung'), findsOneWidget);
    expect(find.text(_en.callsChecklistSamsung), findsOneWidget);

    await tester.tap(find.text(_en.callsChecklistOpenBattery).first);
    await tester.pumpAndSettle();
    expect(systemUi.openedSettings, [CallAlertsSetting.battery]);
  });

  testWidgets('unknown battery values and other makers show no advice', (
    tester,
  ) async {
    await _open(
      tester,
      const CallAlertsReadiness(
        notifications: true,
        fullScreen: true,
        manufacturer: 'google',
      ),
    );
    expect(_row('battery'), findsNothing);
    expect(_row('power-save'), findsNothing);
    expect(_row('samsung'), findsNothing);
  });
}
