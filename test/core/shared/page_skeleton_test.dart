import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/shared/widgets/page_skeleton.dart';
import 'package:luvzy_app/shared/widgets/skeletons.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../helpers/pump_app.dart';

void main() {
  tearDown(() => Skeletons.animate = false);

  Widget content(void Function() onTap) => Column(
    children: [
      const Text('Real heading'),
      ElevatedButton(onPressed: onTap, child: const Text('Tap me')),
    ],
  );

  testWidgets('draws its child as bones, announces Loading once and ignores '
      'taps', (tester) async {
    var taps = 0;
    final semantics = tester.ensureSemantics();
    await pumpApp(tester, PageSkeleton(child: content(() => taps++)));

    expect(find.byWidgetPredicate((w) => w is Skeletonizer), findsOneWidget);
    await tester.tap(find.text('Tap me'), warnIfMissed: false);
    expect(taps, 0);
    expect(find.bySemanticsLabel('Loading…'), findsOneWidget);
    expect(find.bySemanticsLabel('Real heading'), findsNothing);
    semantics.dispose();
  });

  testWidgets(
    'animates only when allowed (Skeletons.animate, reduced motion)',
    (tester) async {
      Future<bool> animating({bool reduce = false}) async {
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: MaterialApp(home: PageSkeleton(child: content(() {}))),
          ),
        );
        await tester.pump();
        return tester.binding.transientCallbackCount > 0;
      }

      Skeletons.animate = false;
      expect(await animating(), isFalse);
      Skeletons.animate = true;
      expect(await animating(reduce: true), isFalse);
      expect(await animating(), isTrue);
    },
  );

  testWidgets('SkeletonBone and SkeletonIgnore are transparent outside a '
      'skeleton', (tester) async {
    await pumpApp(
      tester,
      const Column(
        children: [
          SkeletonBone(child: Text('kept')),
          SkeletonIgnore(child: Text('also kept')),
        ],
      ),
    );
    expect(find.text('kept'), findsOneWidget);
    expect(find.text('also kept'), findsOneWidget);
  });
}
