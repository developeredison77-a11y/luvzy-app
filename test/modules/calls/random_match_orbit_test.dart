import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/random/presentation/widgets/match_countdown_ring.dart';
import 'package:luvzy_app/modules/calls/random/presentation/widgets/random_match_orbit.dart';

import '../../helpers/pump_app.dart';

List<String> _photos(int n) => [
  for (var i = 0; i < n; i++) 'https://cdn.example.test/p$i.jpg',
];

Widget _orbit(int n, {bool animate = true}) => Center(
  child: RandomMatchOrbit(photos: _photos(n), animate: animate, size: 320),
);

void main() {
  for (final n in [0, 3, 8]) {
    testWidgets('orbit renders with $n photos', (tester) async {
      await pumpApp(tester, _orbit(n));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(RandomMatchOrbit), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('animate:false schedules no frames', (tester) async {
    await pumpApp(tester, _orbit(8, animate: false));
    await tester.pump(const Duration(seconds: 5));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('disableAnimations gives a static frame', (tester) async {
    await pumpApp(
      tester,
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _orbit(8),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('animating orbit keeps scheduling frames', (tester) async {
    await pumpApp(tester, _orbit(8));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('disposing leaves no pending timers', (tester) async {
    await pumpApp(tester, _orbit(8));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    // The test binding fails the test if a timer is still pending.
  });

  group('MatchCountdownRing', () {
    Widget ring(int s) => Center(
      child: MatchCountdownRing(
        secondsLeft: s,
        total: 5,
        photoUrl: 'https://cdn.example.test/h.jpg',
        size: 240,
      ),
    );

    testWidgets('shows seconds left, changes, and announces them', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, ring(3));
      await tester.pump();
      expect(find.text('3'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Connecting in 3 seconds...'),
        findsOneWidget,
      );

      await pumpApp(tester, ring(2));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('2'), findsOneWidget);
      expect(find.text('3'), findsNothing);
      expect(
        find.bySemanticsLabel('Connecting in 2 seconds...'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('disposing leaves no pending timers', (tester) async {
      await pumpApp(tester, ring(5));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });
  });
}
