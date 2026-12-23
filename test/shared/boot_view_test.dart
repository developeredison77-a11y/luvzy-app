// The app-opening screen: the LUVZY wordmark over a three-dot loader whose dots
// fade in and out left to right, in #A78BFA on a transparent background, and
// stay still with reduced motion.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/shared/style/palette.dart';
import 'package:luvzy_app/shared/widgets/boot_view.dart';

Widget _app({bool reduceMotion = false}) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: const BootView(),
    ),
  ),
);

List<double> _opacities(WidgetTester tester) => tester
    .widgetList<FadeTransition>(
      find.descendant(
        of: find.byType(ProgressiveDotLoader),
        matching: find.byType(FadeTransition),
      ),
    )
    .map((fade) => fade.opacity.value)
    .toList();

void main() {
  testWidgets('shows three lilac dots instead of a round spinner', (
    tester,
  ) async {
    await tester.pumpWidget(_app());

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(ProgressiveDotLoader), findsOneWidget);
    final dots = tester.widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(ProgressiveDotLoader),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(dots, hasLength(3));
    for (final dot in dots) {
      final decoration = dot.decoration as BoxDecoration;
      expect(decoration.color, Palette.lilac);
      expect(decoration.color, const Color(0xFFA78BFA));
      expect(decoration.shape, BoxShape.circle);
    }
    // Transparent: the loader paints no background of its own.
    expect(
      find.descendant(
        of: find.byType(ProgressiveDotLoader),
        matching: find.byType(ColoredBox),
      ),
      findsNothing,
    );
  });

  testWidgets('the dots light up one after another, left to right', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    const period = ProgressiveDotLoader.period;

    // Each dot peaks a third of a cycle after the one on its left (1/6, 1/2
    // and 5/6 of the cycle).
    int brightest() {
      final values = _opacities(tester);
      return values.indexOf(values.reduce((a, b) => a > b ? a : b));
    }

    await tester.pump(period * (1 / 6));
    expect(brightest(), 0);
    expect(_opacities(tester)[0], closeTo(1, 0.01));
    await tester.pump(period * (1 / 3));
    expect(brightest(), 1);
    expect(_opacities(tester)[1], closeTo(1, 0.01));
    await tester.pump(period * (1 / 3));
    expect(brightest(), 2);
    expect(_opacities(tester)[2], closeTo(1, 0.01));
    // The next cycle starts again on the left.
    await tester.pump(period * (1 / 3));
    expect(brightest(), 0);
  });

  testWidgets('the wave never pauses: a dot is always lit, across cycles', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    const period = ProgressiveDotLoader.period;
    const steps = 48;
    var previous = _opacities(tester);
    // Two full cycles in small steps: no moment where every dot rests, and
    // no jump between frames (including the wrap from one cycle to the next).
    for (var i = 0; i < steps * 2; i++) {
      await tester.pump(period ~/ steps);
      final values = _opacities(tester);
      expect(
        values.reduce((a, b) => a > b ? a : b),
        greaterThan(0.5),
        reason: 'step $i: one dot is always lighting up',
      );
      for (var d = 0; d < 3; d++) {
        expect(
          (values[d] - previous[d]).abs(),
          lessThan(0.2),
          reason: 'step $i dot $d moves smoothly',
        );
      }
      previous = values;
    }
  });

  testWidgets('with reduced motion the dots stay still', (tester) async {
    await tester.pumpWidget(_app(reduceMotion: true));

    expect(
      find.descendant(
        of: find.byType(ProgressiveDotLoader),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
    // Nothing keeps scheduling frames.
    await tester.pump(const Duration(seconds: 2));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('stops animating once the boot screen is gone', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(milliseconds: 300));

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
