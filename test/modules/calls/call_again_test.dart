// The call buttons on call history rows: model parsing and the tile
// buttons. The page rule and the startCall hand-off live in calls_page_test.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/widgets/call_history_tile.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';

import '../../fakes/calls/call_harness.dart';
import '../../helpers/pump_app.dart';

CallRecord _call({
  String type = 'video',
  Object? options = const {'audio': true, 'video': true},
  bool omitOptions = false,
}) {
  final json = callJson(status: 'ended', type: type, answered: true);
  final peer = Map<String, Object?>.from(json['peer']! as Map);
  if (!omitOptions) peer['call_options'] = options;
  json['peer'] = peer;
  return callRecord(json);
}

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  group('call_options parsing', () {
    test('null and missing read as no options', () {
      expect(_call(options: null).peer.callOptions, isNull);
      expect(_call(omitOptions: true).peer.callOptions, isNull);
    });

    test('both flags are read', () {
      final options = _call(
        options: {'audio': false, 'video': true},
      ).peer.callOptions;
      expect(options, const CallOptions(audio: false, video: true));
      expect(options!.allows(CallType.video), isTrue);
      expect(options.allows(CallType.audio), isFalse);
    });

    test('a missing flag reads as off', () {
      final options = _call(options: {'video': true}).peer.callOptions;
      expect(options, const CallOptions(audio: false, video: true));
    });
  });

  group('call buttons on the tile', () {
    final audioButton = find.byKey(const ValueKey('call-again-audio'));
    final videoButton = find.byKey(const ValueKey('call-again-video'));
    final menuButton = find.byKey(const ValueKey('call-again-menu'));
    const both = [CallType.audio, CallType.video];

    Future<void> pumpTile(
      WidgetTester tester,
      CallRecord call, {
      List<CallType> types = const [],
      void Function(CallType)? onCall,
    }) => pumpApp(
      tester,
      CallHistoryTile(
        call: call,
        onRemove: () {},
        callTypes: types,
        onCall: onCall,
      ),
    );

    void narrow(WidgetTester tester, double scale) {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
    }

    testWidgets('two types, wide: two 48px buttons start their own type', (
      tester,
    ) async {
      final started = <CallType>[];
      await pumpTile(tester, _call(), types: both, onCall: started.add);
      expect(audioButton, findsOneWidget);
      expect(videoButton, findsOneWidget);
      expect(menuButton, findsNothing);
      expect(find.byIcon(Icons.call_outlined), findsOneWidget);
      expect(find.byIcon(Icons.videocam_rounded), findsOneWidget);
      expect(find.byTooltip('Call Ananya again'), findsOneWidget);
      expect(find.byTooltip('Video call Ananya again'), findsOneWidget);
      expect(tester.getSize(audioButton), const Size(48, 48));
      expect(tester.getSize(videoButton), const Size(48, 48));
      // Fixed order: audio, then video.
      expect(
        tester.getRect(audioButton).right,
        lessThanOrEqualTo(tester.getRect(videoButton).left + .1),
      );
      await tester.tap(videoButton);
      await tester.tap(audioButton);
      expect(started, [CallType.video, CallType.audio]);
    });

    testWidgets('only video allowed shows one video button on an audio row', (
      tester,
    ) async {
      final started = <CallType>[];
      await pumpTile(
        tester,
        _call(type: 'audio'),
        types: const [CallType.video],
        onCall: started.add,
      );
      expect(videoButton, findsOneWidget);
      expect(audioButton, findsNothing);
      expect(menuButton, findsNothing);
      expect(find.byTooltip('Video call Ananya again'), findsOneWidget);
      await tester.tap(videoButton);
      expect(started, [CallType.video]);
    });

    testWidgets('only audio allowed shows one audio button on a video row', (
      tester,
    ) async {
      final started = <CallType>[];
      await pumpTile(
        tester,
        _call(),
        types: const [CallType.audio],
        onCall: started.add,
      );
      expect(audioButton, findsOneWidget);
      expect(videoButton, findsNothing);
      await tester.tap(audioButton);
      expect(started, [CallType.audio]);
    });

    testWidgets('is hidden without a callback or without types', (
      tester,
    ) async {
      await pumpTile(tester, _call(), types: both);
      expect(audioButton, findsNothing);
      expect(videoButton, findsNothing);
      expect(menuButton, findsNothing);
      await pumpTile(tester, _call(), onCall: (_) {});
      expect(audioButton, findsNothing);
      expect(videoButton, findsNothing);
      expect(menuButton, findsNothing);
    });

    // A very long name on a narrow phone, also with large text: the name
    // wraps/ellipsizes, the chip moves under the time and, when two buttons
    // no longer fit, one menu button offers both types. No overflow.
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('long name at 320 px, text scale $scale, does not overflow', (
        tester,
      ) async {
        narrow(tester, scale);
        final json = callJson(status: 'ended', type: 'video', answered: true);
        final peer = Map<String, Object?>.from(json['peer']! as Map)
          ..['name'] =
              'Alexandrina Maximiliana Venkataraghavan Subramaniam Krishnamurthy'
          ..['call_options'] = const {'audio': true, 'video': true};
        json['peer'] = peer;
        await pumpTile(tester, callRecord(json), types: both, onCall: (_) {});
        expect(tester.takeException(), isNull);
        final shown = scale == 1.0 ? [audioButton, videoButton] : [menuButton];
        for (final button in shown) {
          expect(button, findsOneWidget);
          expect(tester.getSize(button), const Size(48, 48));
          // The button stays fully on screen.
          expect(tester.getRect(button).right, lessThanOrEqualTo(320));
        }
        expect(scale == 1.0 ? menuButton : audioButton, findsNothing);
      });
    }

    for (final scale in [1.3, 2.0]) {
      testWidgets(
        'narrow row at scale $scale: menu offers both, video starts',
        (tester) async {
          narrow(tester, scale);
          final started = <CallType>[];
          await pumpTile(tester, _call(), types: both, onCall: started.add);
          expect(menuButton, findsOneWidget);
          expect(find.byTooltip('Call Ananya'), findsOneWidget);
          expect(find.byIcon(Icons.call_outlined), findsOneWidget);
          await tester.tap(menuButton);
          await tester.pumpAndSettle();
          expect(find.text('Audio call'), findsOneWidget);
          expect(find.text('Video call'), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('call-menu-video')));
          await tester.pumpAndSettle();
          expect(started, [CallType.video]);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('the details dialog offers the allowed actions', (
      tester,
    ) async {
      final started = <CallType>[];
      await pumpTile(tester, _call(), types: both, onCall: started.add);
      await tester.tap(find.text('Ananya'));
      await tester.pumpAndSettle();
      final video = find.byKey(const ValueKey('call-details-video'));
      expect(find.byKey(const ValueKey('call-details-audio')), findsOneWidget);
      expect(video, findsOneWidget);
      await tester.tap(video);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(started, [CallType.video]);
    });

    testWidgets('the details dialog has no actions when nothing is allowed', (
      tester,
    ) async {
      await pumpTile(tester, _call(), onCall: (_) {});
      await tester.tap(find.text('Ananya'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byKey(const ValueKey('call-details-audio')), findsNothing);
      expect(find.byKey(const ValueKey('call-details-video')), findsNothing);
    });
  });
}
