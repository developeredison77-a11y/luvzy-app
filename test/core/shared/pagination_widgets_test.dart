import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/shared/widgets/page_scroll.dart';
import 'package:luvzy_app/shared/widgets/page_sliver_scroll.dart';
import 'package:luvzy_app/shared/widgets/pagination/load_more_trigger.dart';
import 'package:luvzy_app/shared/widgets/pagination/pagination_footer.dart';

import '../../helpers/pump_app.dart';

const _headerKey = ValueKey('header');
const _bodyKey = ValueKey('body');

/// [ScrollController] that reveals whether anything listens to it.
class _ListenerController extends ScrollController {
  bool get listening => hasListeners;
}

/// A list of [rows] 100px rows under a [LoadMoreTrigger], rebuilt whenever
/// [state] changes.
class _Harness extends StatelessWidget {
  const _Harness({
    required this.state,
    required this.controller,
    required this.onLoadMore,
    this.reverse = false,
    this.useController = true,
  });

  final ValueNotifier<({int rows, bool enabled})> state;
  final ScrollController controller;
  final VoidCallback onLoadMore;
  final bool reverse;
  final bool useController;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: state,
      builder: (context, value, _) => LoadMoreTrigger(
        enabled: value.enabled,
        itemCount: value.rows,
        controller: useController ? controller : null,
        onLoadMore: onLoadMore,
        child: ListView.builder(
          controller: controller,
          reverse: reverse,
          itemCount: value.rows,
          itemExtent: 100,
          itemBuilder: (context, i) => Text('row $i'),
        ),
      ),
    );
  }
}

Future<void> _pumpHarness(
  WidgetTester tester, {
  required ValueNotifier<({int rows, bool enabled})> state,
  required ScrollController controller,
  required VoidCallback onLoadMore,
  bool reverse = false,
  bool useController = true,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: _Harness(
        state: state,
        controller: controller,
        onLoadMore: onLoadMore,
        reverse: reverse,
        useController: useController,
      ),
    ),
  ),
);

void main() {
  group('LoadMoreTrigger', () {
    late _ListenerController controller;
    late int calls;

    setUp(() {
      controller = _ListenerController();
      calls = 0;
    });
    tearDown(() => controller.dispose());

    testWidgets('fires once near the bottom, not before', (tester) async {
      final state = ValueNotifier((rows: 30, enabled: true));
      addTearDown(state.dispose);
      await _pumpHarness(
        tester,
        state: state,
        controller: controller,
        onLoadMore: () => calls++,
      );
      expect(calls, 0);

      controller.jumpTo(1000);
      await tester.pump();
      expect(calls, 0);

      controller.jumpTo(2000);
      await tester.pump();
      expect(calls, 1);

      await tester.pump();
      await tester.pump();
      expect(calls, 1);
    });

    testWidgets('re-checks after a rebuild that changes nothing it keys on', (
      tester,
    ) async {
      var enabled = true;
      late StateSetter rebuild;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return LoadMoreTrigger(
                  enabled: enabled,
                  itemCount: 30,
                  controller: controller,
                  onLoadMore: () => calls++,
                  child: ListView.builder(
                    controller: controller,
                    itemCount: 30,
                    itemExtent: 100,
                    itemBuilder: (context, i) => Text('row $i'),
                  ),
                );
              },
            ),
          ),
        ),
      );
      expect(calls, 0);

      // Near the end: the scroll fires one check, as a page request.
      controller.jumpTo(2400);
      await tester.pump();
      expect(calls, 1);
      await tester.pump();
      expect(calls, 1);

      // Same enabled, same itemCount: one rebuild fires exactly once more.
      rebuild(() {});
      await tester.pump();
      await tester.pump();
      expect(calls, 2);
      await tester.pump();
      expect(calls, 2);

      // Several rebuilds in one frame fold into one check.
      rebuild(() {});
      rebuild(() {});
      await tester.pump();
      await tester.pump();
      expect(calls, 3);

      // Disabled: rebuilds never fire.
      enabled = false;
      rebuild(() {});
      await tester.pump();
      rebuild(() {});
      await tester.pump();
      await tester.pump();
      expect(calls, 3);
    });

    testWidgets('does nothing while disabled and keeps no listener', (
      tester,
    ) async {
      final state = ValueNotifier((rows: 30, enabled: false));
      addTearDown(state.dispose);
      await _pumpHarness(
        tester,
        state: state,
        controller: controller,
        onLoadMore: () => calls++,
      );
      controller.jumpTo(2400);
      await tester.pump();
      expect(calls, 0);
      expect(controller.listening, isFalse);

      state.value = (rows: 30, enabled: true);
      await tester.pump();
      await tester.pump();
      expect(calls, 1);
    });

    testWidgets('chains loads while the content does not fill the viewport', (
      tester,
    ) async {
      final state = ValueNotifier((rows: 3, enabled: true));
      addTearDown(state.dispose);
      await _pumpHarness(
        tester,
        state: state,
        controller: controller,
        onLoadMore: () => calls++,
      );
      expect(calls, 1);

      state.value = (rows: 4, enabled: true);
      await tester.pump();
      await tester.pump();
      expect(calls, 2);

      // Enough rows to scroll far: the chain stops.
      state.value = (rows: 40, enabled: true);
      await tester.pump();
      await tester.pump();
      expect(calls, 2);
    });

    testWidgets('works on a reversed list', (tester) async {
      final state = ValueNotifier((rows: 30, enabled: true));
      addTearDown(state.dispose);
      await _pumpHarness(
        tester,
        state: state,
        controller: controller,
        reverse: true,
        onLoadMore: () => calls++,
      );
      // At the newest end (offset 0) the older items are far away.
      expect(controller.position.extentAfter, greaterThan(600));
      expect(calls, 0);

      controller.jumpTo(2000);
      await tester.pump();
      expect(calls, 1);
    });

    testWidgets('folds many scroll events in one frame into one check', (
      tester,
    ) async {
      final state = ValueNotifier((rows: 30, enabled: true));
      addTearDown(state.dispose);
      await _pumpHarness(
        tester,
        state: state,
        controller: controller,
        onLoadMore: () => calls++,
      );
      for (var i = 0; i < 10; i++) {
        controller.jumpTo(2000 + i * 10);
      }
      await tester.pump();
      expect(calls, 1);

      for (var i = 0; i < 10; i++) {
        controller.jumpTo(2100 - i * 10);
      }
      await tester.pump();
      expect(calls, 2);
    });

    testWidgets('listens to notifications without a controller', (
      tester,
    ) async {
      final state = ValueNotifier((rows: 30, enabled: true));
      addTearDown(state.dispose);
      await _pumpHarness(
        tester,
        state: state,
        controller: controller,
        useController: false,
        onLoadMore: () => calls++,
      );
      expect(calls, 0);

      await tester.drag(find.byType(ListView), const Offset(0, -2200));
      await tester.pump();
      await tester.pump();
      expect(calls, greaterThanOrEqualTo(1));
    });

    testWidgets('stops listening when disposed', (tester) async {
      final state = ValueNotifier((rows: 30, enabled: true));
      addTearDown(state.dispose);
      await _pumpHarness(
        tester,
        state: state,
        controller: controller,
        onLoadMore: () => calls++,
      );
      expect(controller.listening, isTrue);
      await tester.pumpWidget(const SizedBox());
      expect(controller.listening, isFalse);
    });
  });

  group('PaginationFooter', () {
    Future<void> pumpFooter(WidgetTester tester, Widget footer) =>
        pumpApp(tester, Column(children: [footer]));

    testWidgets('loading shows the skeleton, inert, as one Loading node', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await pumpFooter(
        tester,
        PaginationFooter(
          hasMore: true,
          loading: true,
          skeleton: GestureDetector(
            onTap: () => taps++,
            child: const SizedBox(key: Key('skeleton'), width: 80, height: 40),
          ),
        ),
      );
      expect(find.byKey(const Key('skeleton')), findsOneWidget);
      await tester.tap(find.byKey(const Key('skeleton')), warnIfMissed: false);
      expect(taps, 0);
      expect(find.bySemanticsLabel(appText.commonLoading), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('failure shows the message and a retry that calls onRetry', (
      tester,
    ) async {
      var retries = 0;
      const failure = Failure(FailureKind.network);
      await pumpFooter(
        tester,
        PaginationFooter(
          hasMore: true,
          failure: failure,
          loading: true,
          shown: 24,
          total: 60,
          onRetry: () => retries++,
        ),
      );
      expect(find.text(appText.failureMessage(failure)), findsOneWidget);
      expect(find.text(appText.discoveryListShowing(24, 60)), findsNothing);
      await tester.tap(find.text(appText.discoveryListTryAgain));
      expect(retries, 1);
    });

    testWidgets('idle with more shows "Showing X of Y" only with a total', (
      tester,
    ) async {
      await pumpFooter(
        tester,
        const PaginationFooter(hasMore: true, shown: 24, total: 60),
      );
      expect(find.text('Showing 24 of 60'), findsOneWidget);

      await pumpFooter(tester, const PaginationFooter(hasMore: true));
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('the end shows nothing', (tester) async {
      await pumpFooter(
        tester,
        const PaginationFooter(hasMore: false, shown: 60, total: 60),
      );
      expect(find.byType(Text), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
    });

    testWidgets('sliver variant renders inside a scroll view', (tester) async {
      await pumpApp(
        tester,
        const CustomScrollView(
          slivers: [SliverPaginationFooter(hasMore: true, shown: 1, total: 2)],
        ),
      );
      expect(find.text('Showing 1 of 2'), findsOneWidget);
    });
  });

  group('PageSliverScroll', () {
    Widget header() => const SizedBox(key: _headerKey, height: 50);
    Widget bodyBox() => const SizedBox(key: _bodyKey, height: 40);

    for (final width in [400.0, 1000.0]) {
      testWidgets('frames content like PageScroll at width $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await pumpApp(tester, PageScroll(children: [header(), bodyBox()]));
        final oldHeader = tester.getRect(find.byKey(_headerKey));
        final oldBody = tester.getRect(find.byKey(_bodyKey));

        await pumpApp(
          tester,
          PageSliverScroll(
            header: [header()],
            body: (context, contentWidth) => [
              SliverToBoxAdapter(child: bodyBox()),
            ],
          ),
        );
        expect(tester.getRect(find.byKey(_headerKey)), oldHeader);
        expect(tester.getRect(find.byKey(_bodyKey)), oldBody);
      });
    }

    testWidgets('hands the body the content width', (tester) async {
      tester.view.physicalSize = const Size(1000, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      double? seen;
      await pumpApp(
        tester,
        PageSliverScroll(
          body: (context, contentWidth) {
            seen = contentWidth;
            return const [SliverToBoxAdapter(child: SizedBox(height: 10))];
          },
        ),
      );
      expect(seen, 720);
    });

    testWidgets('refresh adds the indicator and always-scrollable physics', (
      tester,
    ) async {
      await pumpApp(
        tester,
        PageSliverScroll(
          body: (context, contentWidth) => const [],
          onRefresh: () async {},
        ),
      );
      expect(find.byType(RefreshIndicator), findsOneWidget);

      await pumpApp(
        tester,
        PageSliverScroll(body: (context, contentWidth) => const []),
      );
      expect(find.byType(RefreshIndicator), findsNothing);
    });

    testWidgets('uses the controller and storage key it is given', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await pumpApp(
        tester,
        PageSliverScroll(
          controller: controller,
          storageKey: const PageStorageKey('page'),
          body: (context, contentWidth) => [
            SliverList.builder(
              itemCount: 50,
              itemBuilder: (context, i) =>
                  SizedBox(height: 100, child: Text('row $i')),
            ),
          ],
        ),
      );
      expect(controller.hasClients, isTrue);
      expect(controller.position.maxScrollExtent, greaterThan(0));
    });
  });
}
