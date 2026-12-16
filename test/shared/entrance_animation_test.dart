import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/shared/style/motion.dart';
import 'package:luvzy_app/shared/widgets/entrance_animation.dart';

Widget _host(Widget child, {bool disableAnimations = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: Scaffold(body: child),
  ),
);

double _opacityOf(WidgetTester tester, String label) {
  // No FadeTransition means the item is shown as it is (opacity 1).
  final fades = find.descendant(
    of: find.byKey(ValueKey<Object>(label), skipOffstage: false),
    matching: find.byType(FadeTransition, skipOffstage: false),
  );
  if (fades.evaluate().isEmpty) return 1;
  return tester.widget<FadeTransition>(fades.first).opacity.value;
}

Widget _list(List<String> ids) => EntranceScope(
  child: ListView.builder(
    itemCount: ids.length,
    itemBuilder: (context, i) => EntranceAnimation(
      id: ids[i],
      index: i,
      child: SizedBox(height: 40, child: Text(ids[i])),
    ),
  ),
);

void main() {
  testWidgets('fades in and rises once, then rests at full opacity', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        EntranceScope(
          child: EntranceAnimation(id: 'a', child: const Text('a')),
        ),
      ),
    );
    expect(_opacityOf(tester, 'a'), 0);
    final start = tester.getTopLeft(find.text('a')).dy;
    await tester.pump(Motion.entranceDuration ~/ 2);
    final mid = _opacityOf(tester, 'a');
    expect(mid, greaterThan(0));
    expect(mid, lessThan(1));
    expect(tester.getTopLeft(find.text('a')).dy, lessThan(start));
    await tester.pumpAndSettle();
    expect(_opacityOf(tester, 'a'), 1);
    expect(
      tester.getTopLeft(find.text('a')).dy,
      closeTo(start - Motion.entranceOffset, 0.01),
    );
  });

  testWidgets('never changes the size of its child', (tester) async {
    await tester.pumpWidget(
      _host(
        Center(
          child: EntranceScope(
            child: EntranceAnimation(
              id: 'a',
              child: const SizedBox(width: 120, height: 80, child: Text('a')),
            ),
          ),
        ),
      ),
    );
    final before = tester.getSize(find.byType(EntranceAnimation));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getSize(find.byType(EntranceAnimation)), before);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(EntranceAnimation)), before);
  });

  testWidgets('does not replay on rebuilds of the same ids', (tester) async {
    await tester.pumpWidget(_host(_list(['a', 'b'])));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_host(_list(['a', 'b'])));
    expect(_opacityOf(tester, 'a'), 1);
    expect(_opacityOf(tester, 'b'), 1);
  });

  testWidgets('new ids animate, known ids do not', (tester) async {
    await tester.pumpWidget(_host(_list(['a', 'b'])));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_host(_list(['a', 'b', 'c'])));
    expect(_opacityOf(tester, 'a'), 1);
    expect(_opacityOf(tester, 'c'), 0);
    await tester.pumpAndSettle();
    expect(_opacityOf(tester, 'c'), 1);
  });

  testWidgets('an id that moves to another index keeps its state', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_list(['a', 'b'])));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_host(_list(['b', 'a'])));
    expect(_opacityOf(tester, 'a'), 1);
    expect(_opacityOf(tester, 'b'), 1);
  });

  testWidgets('scrolling away and back does not replay', (tester) async {
    final ids = [for (var i = 0; i < 40; i++) 'item$i'];
    await tester.pumpWidget(_host(_list(ids)));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.text('item0'), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, 3000));
    await tester.pump();
    expect(find.text('item0'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<Object>('item0')),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
  });

  testWidgets('items appearing together are staggered up to the cap', (
    tester,
  ) async {
    final ids = [for (var i = 0; i < 10; i++) 'i$i'];
    await tester.pumpWidget(_host(_list(ids)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // Item 0 has started, item 5 waits for its 200 ms delay.
    expect(_opacityOf(tester, 'i0'), greaterThan(0));
    expect(_opacityOf(tester, 'i5'), 0);
    // Item 7 is past the cap: it shares item 5's delay, not a longer one.
    expect(_opacityOf(tester, 'i7'), 0);
    await tester.pump(const Duration(milliseconds: 180));
    expect(_opacityOf(tester, 'i5'), greaterThan(0));
    expect(_opacityOf(tester, 'i7'), greaterThan(0));
    await tester.pumpAndSettle();
  });

  testWidgets('a later batch starts its stagger from zero', (tester) async {
    final ids = [for (var i = 0; i < 40; i++) 'r$i'];
    await tester.pumpWidget(
      _host(
        EntranceScope(
          child: ListView.builder(
            itemExtent: 100,
            itemCount: ids.length,
            itemBuilder: (context, i) =>
                EntranceAnimation(id: ids[i], index: i, child: Text(ids[i])),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Scroll one item in: index 6, far from the list start, starts at once.
    await tester.drag(find.byType(ListView), const Offset(0, -100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_opacityOf(tester, 'r6'), greaterThan(0));
    await tester.pumpAndSettle();
  });

  testWidgets('an item dropped before it was seen still animates later', (
    tester,
  ) async {
    final ids = [for (var i = 0; i < 40; i++) 'd$i'];
    await tester.pumpWidget(
      _host(
        EntranceScope(
          child: ListView.builder(
            itemExtent: 100,
            cacheExtent: 250,
            itemCount: ids.length,
            itemBuilder: (context, i) =>
                EntranceAnimation(id: ids[i], index: i, child: Text(ids[i])),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // d7 is built in the cache extent but never shown.
    expect(find.text('d7', skipOffstage: false), findsOneWidget);
    expect(_opacityOf(tester, 'd7'), 0);
    // Rebuild the list from scratch: d7's state is dropped.
    await tester.pumpWidget(_host(const SizedBox()));
    await tester.pumpWidget(
      _host(
        EntranceScope(
          child: ListView.builder(
            itemExtent: 100,
            itemCount: ids.length,
            itemBuilder: (context, i) =>
                EntranceAnimation(id: ids[i], index: i, child: Text(ids[i])),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 100));
    final mid = _opacityOf(tester, 'd7');
    expect(mid, greaterThan(0));
    expect(mid, lessThan(1));
    await tester.pumpAndSettle();
  });

  testWidgets('items reached during a fast fling appear at once', (
    tester,
  ) async {
    final ids = [for (var i = 0; i < 400; i++) 'f$i'];
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        EntranceScope(
          child: ListView.builder(
            controller: controller,
            itemExtent: 100,
            itemCount: ids.length,
            itemBuilder: (context, i) =>
                EntranceAnimation(id: ids[i], index: i, child: Text(ids[i])),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // A fling with no drag first, at a phone's 60 frames per second. The
    // first frame has no speed yet, so the row it reveals (up to f8) may
    // animate; everything the fling reaches after that appears at once.
    (controller.position as ScrollPositionWithSingleContext).goBallistic(8000);
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final visible = find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data!)
        .where((id) => int.parse(id.substring(1)) > 8)
        .toList();
    expect(visible, isNotEmpty);
    for (final id in visible) {
      expect(_opacityOf(tester, id), 1, reason: id);
    }
    await tester.pumpAndSettle();
  });

  testWidgets(
    'an item built off screen waits at the start frame until scrolled in',
    (tester) async {
      final ids = [for (var i = 0; i < 20; i++) 'v$i'];
      await tester.pumpWidget(
        _host(
          EntranceScope(
            child: ListView.builder(
              itemExtent: 100,
              itemCount: ids.length,
              itemBuilder: (context, i) =>
                  EntranceAnimation(id: ids[i], index: i, child: Text(ids[i])),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // First screen (600 high): v0 plays at once. v7 is built in the cache
      // extent below the viewport but must not have started.
      expect(_opacityOf(tester, 'v0'), 1);
      expect(find.text('v7', skipOffstage: false), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('v7', skipOffstage: false)).dy,
        greaterThan(600),
      );
      expect(_opacityOf(tester, 'v7'), 0);
      await tester.pump(const Duration(seconds: 1));
      expect(_opacityOf(tester, 'v7'), 0);

      // Scroll it into view: it now animates.
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 100));
      final mid = _opacityOf(tester, 'v7');
      expect(mid, greaterThan(0));
      expect(mid, lessThan(1));
      await tester.pumpAndSettle();
      expect(_opacityOf(tester, 'v7'), 1);
    },
  );

  testWidgets('first-screen items animate immediately in a scrollable', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_list(['a', 'b'])));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_opacityOf(tester, 'a'), greaterThan(0));
    await tester.pumpAndSettle();
    expect(_opacityOf(tester, 'a'), 1);
    expect(_opacityOf(tester, 'b'), 1);
  });

  testWidgets('reduced motion shows the child directly', (tester) async {
    await tester.pumpWidget(_host(_list(['a']), disableAnimations: true));
    expect(find.byType(FadeTransition), findsNothing);
    expect(find.text('a'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('without a scope each widget animates once on first build', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(EntranceAnimation(id: 'a', child: const Text('a'))),
    );
    expect(_opacityOf(tester, 'a'), 0);
    await tester.pumpAndSettle();
    expect(_opacityOf(tester, 'a'), 1);
  });
}
