import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/shared/widgets/busy_spinner.dart';
import 'package:luvzy_app/shared/widgets/gradient_button.dart';
import 'package:luvzy_app/shared/widgets/skeletons.dart';

import '../../helpers/pump_app.dart';

void main() {
  tearDown(() => Skeletons.animate = false);

  group('GradientButton busy', () {
    Future<Size> sizeOf(
      WidgetTester tester, {
      required bool busy,
      bool compact = false,
      String? busyLabel,
      VoidCallback? onPressed,
    }) async {
      await pumpApp(
        tester,
        Center(
          child: GradientButton(
            label: 'Continue',
            icon: Icons.check,
            compact: compact,
            busy: busy,
            busyLabel: busyLabel,
            onPressed: onPressed ?? () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      return tester.getSize(find.byType(GradientButton));
    }

    for (final compact in [false, true]) {
      testWidgets('keeps identical size (compact=$compact)', (tester) async {
        final idle = await sizeOf(tester, busy: false, compact: compact);
        final busy = await sizeOf(
          tester,
          busy: true,
          compact: compact,
          busyLabel: 'Saving',
        );
        expect(busy, idle);
        expect(find.byType(BusySpinner), findsOneWidget);
      });
    }

    testWidgets('ignores taps while busy', (tester) async {
      var taps = 0;
      await sizeOf(tester, busy: true, onPressed: () => taps++);
      await tester.tap(find.byType(GradientButton), warnIfMissed: false);
      expect(taps, 0);
    });

    testWidgets('taps work when idle', (tester) async {
      var taps = 0;
      await sizeOf(tester, busy: false, onPressed: () => taps++);
      await tester.tap(find.byType(GradientButton));
      expect(taps, 1);
      expect(find.byType(BusySpinner), findsNothing);
    });

    testWidgets('shows busyLabel when it fits', (tester) async {
      await sizeOf(tester, busy: true, busyLabel: 'Saving');
      expect(find.text('Saving'), findsOneWidget);
    });

    testWidgets('drops busyLabel when it cannot fit', (tester) async {
      await sizeOf(
        tester,
        busy: true,
        compact: true,
        busyLabel: 'A very long busy label that cannot fit',
      );
      expect(find.byType(BusySpinner), findsOneWidget);
      expect(find.textContaining('very long'), findsNothing);
    });

    testWidgets('announces loading to semantics', (tester) async {
      final handle = tester.ensureSemantics();
      await sizeOf(tester, busy: true);
      expect(find.bySemanticsLabel(RegExp('Loading')), findsOneWidget);
      handle.dispose();
    });
  });

  group('AppOutlineButton busy', () {
    testWidgets('keeps identical size, ignores taps, shows busyLabel', (
      tester,
    ) async {
      var taps = 0;
      Future<Size> measure(bool busy) async {
        await pumpApp(
          tester,
          Center(
            child: AppOutlineButton(
              label: 'Retry now',
              icon: Icons.refresh,
              busy: busy,
              busyLabel: 'Wait',
              onPressed: () => taps++,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        return tester.getSize(find.byType(OutlinedButton));
      }

      final idle = await measure(false);
      final busy = await measure(true);
      expect(busy, idle);
      expect(find.text('Wait'), findsOneWidget);
      await tester.tap(find.byType(OutlinedButton), warnIfMissed: false);
      expect(taps, 0);
    });
  });

  group('skeletons', () {
    testWidgets('primitives render with expected sizes', (tester) async {
      await pumpApp(
        tester,
        const Column(
          children: [
            LoadingSkeleton(height: 40, width: 100),
            SkeletonCircle(size: 32),
            SkeletonLine(width: 80),
            SkeletonListTile(trailing: true),
          ],
        ),
      );
      expect(tester.getSize(find.byType(LoadingSkeleton).first).height, 40);
      expect(
        tester.getSize(find.byType(SkeletonCircle).first),
        const Size(32, 32),
      );
      expect(
        tester.getSize(find.byType(SkeletonLine).first),
        const Size(80, 12),
      );
      // 12 + 8 + 12 content vs 48 avatar, plus 16 padding.
      expect(tester.getSize(find.byType(SkeletonListTile)).height, 48 + 16);
    });

    testWidgets('tile list and card list announce loading', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(
        tester,
        const SingleChildScrollView(
          child: Column(children: [SkeletonTileList(), SkeletonList()]),
        ),
      );
      expect(find.byType(SkeletonListTile), findsNWidgets(5));
      expect(find.bySemanticsLabel('Loading…'), findsNWidgets(2));
      handle.dispose();
    });

    testWidgets('static when animation is disabled by the knob', (
      tester,
    ) async {
      Skeletons.animate = false;
      await pumpApp(tester, const SkeletonList());
      expect(find.byType(ShaderMask), findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets('static under reduce-motion', (tester) async {
      Skeletons.animate = true;
      await pumpApp(
        tester,
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: SkeletonList(),
        ),
      );
      expect(find.byType(ShaderMask), findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets('toggling reduce-motion on, off and on again re-syncs', (
      tester,
    ) async {
      Skeletons.animate = true;
      Future<void> show({required bool reduce}) => pumpApp(
        tester,
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: const SkeletonList(count: 2, itemHeight: 40),
        ),
      );
      await show(reduce: false);
      expect(find.byType(ShaderMask), findsWidgets);
      await show(reduce: true);
      expect(find.byType(ShaderMask), findsNothing);
      await show(reduce: false);
      expect(find.byType(ShaderMask), findsWidgets);
      await show(reduce: true);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('animates when enabled; group shares one shader', (
      tester,
    ) async {
      Skeletons.animate = true;
      await pumpApp(
        tester,
        const Column(
          children: [
            SkeletonList(count: 2, itemHeight: 40),
            LoadingSkeleton(height: 10),
          ],
        ),
      );
      // One group mask for the list, one standalone mask for the lone block.
      expect(find.byType(ShaderMask), findsNWidgets(2));
      final before = tester.widget<ShaderMask>(find.byType(ShaderMask).first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.hasRunningAnimations || tester.binding.hasScheduledFrame,
        isTrue,
      );
      expect(find.byType(ShaderMask), findsNWidgets(2));
      expect(before, isNotNull);
      // Tear down so the ticker stops before the test ends.
      await tester.pumpWidget(const SizedBox());
    });
  });
}
