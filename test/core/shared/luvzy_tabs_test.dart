import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/shared/widgets/luvzy_tabs.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/pump_app.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double width = 320,
  double scale = 1.0,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    ),
  );
  await tester.pump();
}

const _categories = ['All', 'Connections', 'Chats', 'Calls', 'System'];

Widget _tabs({
  required bool expand,
  required List<String> labels,
  required int selected,
  required ValueChanged<int> onSelected,
}) => LuvzyTabs<int>(
  expand: expand,
  items: [
    for (final (i, label) in labels.indexed)
      LuvzyTab(value: i, label: label, key: ValueKey('tab-$i')),
  ],
  selected: selected,
  onSelected: onSelected,
);

void main() {
  setUpAll(loadAppFonts);

  for (final scale in [1.0, 2.0]) {
    testWidgets('expanded tabs fit 320 dp at ${scale}x text', (tester) async {
      var picked = -1;
      await _pump(
        tester,
        _tabs(
          expand: true,
          labels: const ['All', 'Incoming', 'Missed calls'],
          selected: 0,
          onSelected: (i) => picked = i,
        ),
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 3; i++) {
        expect(
          tester.getSize(find.byKey(ValueKey('tab-$i'))).height,
          greaterThanOrEqualTo(48),
        );
      }
      await tester.tap(find.byKey(const ValueKey('tab-1')));
      expect(picked, 1);
    });

    testWidgets('scrollable tabs fit 320 dp at ${scale}x text', (tester) async {
      var picked = -1;
      await _pump(
        tester,
        _tabs(
          expand: false,
          labels: _categories,
          selected: 0,
          onSelected: (i) => picked = i,
        ),
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const ValueKey('tab-0'))).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(find.byKey(const ValueKey('tab-1')));
      expect(picked, 1);
      // The last tab is reachable by scrolling sideways.
      await tester.ensureVisible(find.byKey(const ValueKey('tab-4')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('tab-4')));
      expect(picked, 4);
    });
  }

  testWidgets('the selected tab is announced and shows a check', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      _tabs(
        expand: true,
        labels: const ['All', 'Unread'],
        selected: 1,
        onSelected: (_) {},
      ),
    );
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Unread')),
      matchesSemantics(
        label: 'Unread',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        hasTapAction: true,
        hasFocusAction: true,
        isFocusable: true,
      ),
    );
    handle.dispose();
  });
}
