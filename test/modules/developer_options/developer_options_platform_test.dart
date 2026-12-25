import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/developer_options/data/datasources/developer_options_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('luvzy/developer_options');
  final calls = <String>[];

  void mock(Future<Object?>? Function(MethodCall call)? handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          return handler?.call(call);
        });
  }

  setUp(calls.clear);
  tearDown(() => mock(null));

  test('reads the switch and the actions from the channel', () async {
    mock((call) async => call.method == 'closeApp' ? null : true);
    final platform = MethodChannelDeveloperOptionsPlatform(android: true);
    expect(await platform.isEnabled(), isTrue);
    expect(await platform.openSettings(), isTrue);
    await platform.closeApp();
    expect(calls, ['isEnabled', 'openSettings', 'closeApp']);
  });

  test('a null answer reads as off / not opened', () async {
    mock((call) async => null);
    final platform = MethodChannelDeveloperOptionsPlatform(android: true);
    expect(await platform.isEnabled(), isFalse);
    expect(await platform.openSettings(), isFalse);
  });

  test('off Android nothing is asked and nothing is enabled', () async {
    mock((call) async => true);
    final platform = MethodChannelDeveloperOptionsPlatform(android: false);
    expect(await platform.isEnabled(), isFalse);
    expect(await platform.openSettings(), isFalse);
    await platform.closeApp();
    expect(calls, isEmpty);
  });

  test(
    'actions swallow platform errors; the check lets them through',
    () async {
      mock((call) async => throw PlatformException(code: 'boom'));
      final platform = MethodChannelDeveloperOptionsPlatform(android: true);
      expect(await platform.openSettings(), isFalse);
      await platform.closeApp();
      expect(platform.isEnabled(), throwsA(isA<PlatformException>()));
    },
  );

  test('the native changed call reaches changes', () async {
    final platform = MethodChannelDeveloperOptionsPlatform(android: true);
    final seen = <bool>[];
    final subscription = platform.changes.listen(seen.add);
    addTearDown(subscription.cancel);

    Future<void> fromNative(Object? value) => TestDefaultBinaryMessengerBinding
        .instance
        .defaultBinaryMessenger
        .handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('changed', value),
          ),
          (_) {},
        );
    await fromNative(true);
    await fromNative(false);
    await fromNative('junk');
    await Future<void>.delayed(Duration.zero);
    expect(seen, [true, false]);
  });

  test('off Android there are no changes', () async {
    final platform = MethodChannelDeveloperOptionsPlatform(android: false);
    expect(await platform.changes.toList(), isEmpty);
  });

  test('a missing plugin is handled like a failed action', () async {
    // No handler registered: MissingPluginException.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    final platform = MethodChannelDeveloperOptionsPlatform(android: true);
    expect(await platform.openSettings(), isFalse);
    await platform.closeApp();
    expect(platform.isEnabled(), throwsA(isA<MissingPluginException>()));
  });
}
