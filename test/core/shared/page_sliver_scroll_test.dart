import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/shared/widgets/page_sliver_scroll.dart';

void main() {
  testWidgets('a height-only constraint change does not rebuild the body', (
    tester,
  ) async {
    var builds = 0;
    final height = ValueNotifier<double>(600);
    addTearDown(height.dispose);
    final page = PageSliverScroll(
      body: (context, width) {
        builds++;
        return [
          const SliverToBoxAdapter(
            child: SizedBox(height: 40, child: Text('x')),
          ),
        ];
      },
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800)),
          child: ValueListenableBuilder<double>(
            valueListenable: height,
            builder: (context, h, _) => Align(
              child: SizedBox(width: 400, height: h, child: page),
            ),
          ),
        ),
      ),
    );
    expect(builds, 1);
    height.value = 400;
    await tester.pump();
    height.value = 300;
    await tester.pump();
    expect(builds, 1);
    expect(find.text('x'), findsOneWidget);
  });
}
