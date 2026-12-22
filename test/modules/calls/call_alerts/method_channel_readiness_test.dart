import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/data/services/method_channel_incoming_call_system_ui.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_alerts.dart';

const _channel = MethodChannel('luvzy/incoming_call');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];

  void answer(Object? Function(MethodCall call) handler) {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          return handler(call);
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, null),
    );
  }

  final ui = MethodChannelIncomingCallSystemUi(android: true);

  test('maps every readiness key', () async {
    answer(
      (_) => {
        'notifications': true,
        'callChannel': false,
        'fullScreen': false,
        'batteryOptimized': true,
        'powerSaveMode': false,
        'backgroundRestricted': true,
        'manufacturer': 'Samsung',
      },
    );
    final readiness = await ui.readiness();
    expect(readiness.notifications, isTrue);
    expect(readiness.callChannel, isFalse);
    expect(readiness.fullScreen, isFalse);
    expect(readiness.batteryOptimized, isTrue);
    expect(readiness.powerSaveMode, isFalse);
    expect(readiness.backgroundRestricted, isTrue);
    expect(readiness.manufacturer, 'samsung');
    expect(readiness.isSamsung, isTrue);
  });

  test('older native code: missing keys are unknown, never blocking', () async {
    answer((_) => {'notifications': true, 'fullScreen': true});
    final readiness = await ui.readiness();
    expect(readiness.callChannel, isTrue);
    expect(readiness.batteryOptimized, isNull);
    expect(readiness.powerSaveMode, isNull);
    expect(readiness.backgroundRestricted, isNull);
    expect(readiness.manufacturer, '');
    expect(readiness.isReady, isTrue);
    expect(readiness.needsBatteryAdvice, isFalse);
  });

  test('openSettings(battery) calls openBatterySettings', () async {
    answer((_) => null);
    await ui.openSettings(CallAlertsSetting.battery);
    expect(calls.single.method, 'openBatterySettings');
  });
}
