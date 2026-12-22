import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/call_alerts/presentation/widgets/ring_device_required_dialog.dart';

import '../../../helpers/pump_app.dart';

final _en = appText;
final _owner = Object();

Failure _refused(String reason) => Failure(
  FailureKind.conflict,
  statusCode: 409,
  code: 'ring_device_required',
  reason: reason,
);

class _Probe {
  int retries = 0;
  int fallbacks = 0;
  int checklists = 0;
}

Future<void> _handle(WidgetTester tester, _Probe probe, Failure failure) async {
  await pumpApp(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => handleRingDeviceRequired(
          context,
          _owner,
          failure,
          retry: () => probe.retries++,
          fallback: () => probe.fallbacks++,
          openChecklist: (_) async => probe.checklists++,
        ),
        child: const Text('go'),
      ),
    ),
  );
  await tester.tap(find.text('go'));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => ringDeviceRetryDone(_owner));

  test('the reason picks the text', () {
    expect(
      _en.failureMessage(_refused('notifications_denied')),
      _en.presenceRingDeviceRequiredNotifications,
    );
    expect(
      _en.failureMessage(_refused('call_alerts_blocked')),
      _en.presenceRingDeviceRequiredChannel,
    );
    expect(
      _en.failureMessage(_refused('no_device')),
      _en.presenceRingDeviceRequiredNoDevice,
    );
    expect(
      _en.failureMessage(
        const Failure(FailureKind.conflict, code: 'ring_device_required'),
      ),
      _en.presenceRingDeviceRequiredNoDevice,
    );
  });

  testWidgets('shows the reason, opens the checklist, retries once', (
    tester,
  ) async {
    final probe = _Probe();
    await _handle(tester, probe, _refused('notifications_denied'));

    expect(
      find.text(_en.presenceRingDeviceRequiredNotifications),
      findsOneWidget,
    );
    await tester.tap(find.text(_en.presenceCheckSetup).last);
    await tester.pumpAndSettle();

    expect(probe.checklists, 1);
    expect(probe.retries, 1);
    expect(probe.fallbacks, 0);
  });

  testWidgets('the channel reason has its own text', (tester) async {
    await _handle(tester, _Probe(), _refused('call_alerts_blocked'));

    expect(find.text(_en.presenceRingDeviceRequiredChannel), findsOneWidget);
  });

  testWidgets('dismissing the dialog falls back to the toast, no retry', (
    tester,
  ) async {
    final probe = _Probe();
    await _handle(tester, probe, _refused('no_device'));
    await tester.tap(find.text(_en.commonActionCancel));
    await tester.pumpAndSettle();

    expect(probe.checklists, 0);
    expect(probe.retries, 0);
    expect(probe.fallbacks, 1);
  });

  testWidgets('a refusal after the retry is only a toast, never a loop', (
    tester,
  ) async {
    final probe = _Probe();
    await _handle(tester, probe, _refused('no_device'));
    await tester.tap(find.text(_en.presenceCheckSetup).last);
    await tester.pumpAndSettle();
    expect(probe.retries, 1);

    // The retry was refused again.
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(probe.fallbacks, 1);
    expect(probe.retries, 1);
    expect(probe.checklists, 1);
    expect(find.text(_en.presenceCheckSetup), findsNothing);
  });

  testWidgets('a non-ring failure after the retry re-arms the next refusal', (
    tester,
  ) async {
    final probe = _Probe();
    await _handle(tester, probe, _refused('no_device'));
    await tester.tap(find.text(_en.presenceCheckSetup).last);
    await tester.pumpAndSettle();
    expect(probe.retries, 1);

    // The retry failed with a network error, not a ring refusal.
    ringDeviceRetryFailed(_owner, const Failure(FailureKind.network));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.text(_en.presenceRingDeviceRequiredNoDevice), findsOneWidget);
    expect(probe.fallbacks, 0);
  });
}
