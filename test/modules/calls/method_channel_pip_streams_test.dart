import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/data/services/method_channel_call_picture_in_picture.dart';
import 'package:luvzy_app/modules/calls/data/services/method_channel_ongoing_call_controls.dart';
import 'package:luvzy_app/modules/calls/domain/entities/ongoing_call_ui.dart';

// The native side has one sink per event channel and Flutter keeps one message
// handler per channel name, so both blocs that listen must share one stream.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const codec = StandardMethodCodec();

  Future<void> emit(String channel, Object? event) =>
      messenger.handlePlatformMessage(
        channel,
        codec.encodeSuccessEnvelope(event),
        (_) {},
      );

  void stubListen(String channel) {
    messenger.setMockMethodCallHandler(
      MethodChannel(channel),
      (call) async => null,
    );
  }

  tearDown(() {
    messenger.setMockMethodCallHandler(
      const MethodChannel('luvzy/call_ui/pip'),
      null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('luvzy/call_ui/actions'),
      null,
    );
  });

  test('two listeners of PiP changes both get one platform event', () async {
    stubListen('luvzy/call_ui/pip');
    final pip = MethodChannelCallPictureInPicture(android: true);
    final first = <CallPipChange>[];
    final second = <CallPipChange>[];
    final a = pip.changes.listen(first.add);
    final b = pip.changes.listen(second.add);
    await Future<void>.delayed(Duration.zero);

    await emit('luvzy/call_ui/pip', {'inPip': true, 'dismissed': false});
    await Future<void>.delayed(Duration.zero);

    expect(first, hasLength(1));
    expect(second, hasLength(1));
    expect(first.single.inPip, isTrue);
    await a.cancel();
    await b.cancel();
  });

  test(
    'two listeners of call control actions both get one platform event',
    () async {
      stubListen('luvzy/call_ui/actions');
      final controls = MethodChannelOngoingCallControls(android: true);
      final first = <CallControlAction>[];
      final second = <CallControlAction>[];
      final a = controls.actions.listen(first.add);
      final b = controls.actions.listen(second.add);
      await Future<void>.delayed(Duration.zero);

      await emit('luvzy/call_ui/actions', 'hangUp');
      await Future<void>.delayed(Duration.zero);

      expect(first, [CallControlAction.hangUp]);
      expect(second, [CallControlAction.hangUp]);
      await a.cancel();
      await b.cancel();
    },
  );
}
