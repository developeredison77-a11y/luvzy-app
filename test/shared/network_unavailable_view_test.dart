// The "Network Not Available" screen: its texts, the Retry callback, and no
// overflow on a 320 dp phone at text scale 2.0.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/shared/widgets/network_unavailable_view.dart';

import '../helpers/pump_app.dart';

Future<void> _pump(
  WidgetTester tester,
  VoidCallback onRetry, {
  double width = 400,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpApp(
    tester,
    SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: NetworkUnavailableView(onRetry: onRetry),
    ),
  );
}

void main() {
  testWidgets('shows the title, message, Retry and the tips', (tester) async {
    await _pump(tester, () {});
    final text = appText;

    expect(find.text('Network Not Available'), findsOneWidget);
    expect(find.text(text.networkUnavailableMessage), findsOneWidget);
    expect(find.text(text.commonActionRetry), findsOneWidget);
    expect(find.text(text.networkUnavailableTipsTitle), findsOneWidget);
    expect(find.text(text.networkUnavailableTipData), findsOneWidget);
    expect(find.text(text.networkUnavailableTipSignal), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Retry calls back once per tap', (tester) async {
    var taps = 0;
    await _pump(tester, () => taps++);

    await tester.ensureVisible(find.text(appText.commonActionRetry));
    await tester.tap(find.text(appText.commonActionRetry));
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('does not overflow at 320 dp and text scale 2.0', (tester) async {
    await _pump(tester, () {}, width: 320, textScale: 2);

    expect(tester.takeException(), isNull);
    expect(find.text('Network Not Available'), findsOneWidget);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -600),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
