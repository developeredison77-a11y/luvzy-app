import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/data/services/plugin_call_permissions.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  PluginCallPermissions build({
    required PermissionStatus microphone,
    PermissionStatus camera = PermissionStatus.granted,
    required Future<Object?> Function() bluetooth,
    bool android = true,
  }) => PluginCallPermissions(
    requestAll: (list) async => {
      for (final permission in list)
        permission: permission == Permission.microphone ? microphone : camera,
    },
    requestBluetooth: bluetooth,
    isAndroid: android,
  );

  test('denied microphone asks no Bluetooth permission', () async {
    var asked = 0;
    final permissions = build(
      microphone: PermissionStatus.denied,
      bluetooth: () async => asked++,
    );
    expect(
      await permissions.request(video: false),
      CallPermissionResult.denied,
    );
    expect(asked, 0);
  });

  test('denied camera on a video call asks no Bluetooth permission', () async {
    var asked = 0;
    final permissions = build(
      microphone: PermissionStatus.granted,
      camera: PermissionStatus.permanentlyDenied,
      bluetooth: () async => asked++,
    );
    expect(
      await permissions.request(video: true),
      CallPermissionResult.permanentlyDenied,
    );
    expect(asked, 0);
  });

  test('a pending Bluetooth dialog never delays the answer', () async {
    final gate = Completer<Object?>();
    var asked = 0;
    final permissions = build(
      microphone: PermissionStatus.granted,
      bluetooth: () {
        asked++;
        return gate.future;
      },
    );
    final result = await permissions
        .request(video: false)
        .timeout(const Duration(seconds: 1));
    expect(result, CallPermissionResult.granted);
    expect(asked, 1);
    gate.complete(null);
  });

  test('a failing Bluetooth request never breaks the call', () async {
    final permissions = build(
      microphone: PermissionStatus.granted,
      bluetooth: () async => throw StateError('no bluetooth'),
    );
    expect(
      await permissions.request(video: false),
      CallPermissionResult.granted,
    );
    await Future<void>.delayed(Duration.zero);
  });

  test('other platforms ask no Bluetooth permission', () async {
    var asked = 0;
    final permissions = build(
      microphone: PermissionStatus.granted,
      bluetooth: () async => asked++,
      android: false,
    );
    expect(
      await permissions.request(video: false),
      CallPermissionResult.granted,
    );
    expect(asked, 0);
  });
}
