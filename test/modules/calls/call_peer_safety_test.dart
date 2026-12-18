// Report and block for the other member on the call summary and in the
// history tile's details (Google Play UGC rule for 1:1 live features).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/bloc/call_summary_state.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/widgets/call_summary_view.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/widgets/call_history_tile.dart';
import 'package:luvzy_app/modules/safety/block/presentation/widgets/block_member_sheet.dart';
import 'package:luvzy_app/modules/safety/domain/entities/blocked_member.dart';
import 'package:luvzy_app/modules/safety/report/presentation/widgets/report_member_sheet.dart';

import '../../fakes/calls/call_harness.dart';
import '../../helpers/pump_app.dart';

final _en = appText;

void _ignoreTestFontOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

void main() {
  group('call summary', () {
    final call = callRecord(
      callJson(status: 'ended', duration: 140, answered: true),
    );
    final reports = <ReportTarget>[];
    final blocks = <BlockTarget>[];

    setUp(() {
      reports.clear();
      blocks.clear();
    });

    Future<void> pumpSummary(
      WidgetTester tester, {
      CallSummaryShown? state,
      Future<ReportOutcome?> Function(BuildContext, ReportTarget)? report,
      Future<BlockScope?> Function(BuildContext, BlockTarget)? block,
    }) => pumpApp(
      tester,
      CallSummaryView(
        state: state ?? CallSummaryReady(call: call, reason: null),
        onDone: () {},
        reportSheet:
            report ??
            (context, target) async {
              reports.add(target);
              return null;
            },
        blockSheet:
            block ??
            (context, target) async {
              blocks.add(target);
              return BlockScope.all;
            },
      ),
      scaffold: false,
    );

    testWidgets('shows Report and Block next to Done', (tester) async {
      await pumpSummary(tester);
      expect(find.byKey(const ValueKey('call-summary-report')), findsOneWidget);
      expect(find.byKey(const ValueKey('call-summary-block')), findsOneWidget);
      expect(find.text(_en.callsReportAction), findsOneWidget);
      expect(find.text(_en.callsBlockAction), findsOneWidget);
      expect(find.byKey(const ValueKey('call-summary-done')), findsOneWidget);
    });

    testWidgets('Report opens the report sheet for the other member', (
      tester,
    ) async {
      await pumpSummary(tester);
      await tester.tap(find.byKey(const ValueKey('call-summary-report')));
      await tester.pumpAndSettle();
      expect(reports, hasLength(1));
      expect(reports.single.userId, call.peer.id);
      expect(reports.single.name, call.peer.name);
      expect(blocks, isEmpty);
    });

    testWidgets('Block opens the block flow for the other member', (
      tester,
    ) async {
      await pumpSummary(tester);
      await tester.tap(find.byKey(const ValueKey('call-summary-block')));
      await tester.pumpAndSettle();
      expect(blocks, hasLength(1));
      expect(blocks.single.userId, call.peer.id);
      expect(reports, isEmpty);
    });

    testWidgets('a second tap while the sheet is open is ignored', (
      tester,
    ) async {
      final gate = Completer<ReportOutcome?>();
      var opened = 0;
      await pumpSummary(
        tester,
        report: (context, target) {
          opened++;
          return gate.future;
        },
      );
      await tester.tap(find.byKey(const ValueKey('call-summary-report')));
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('call-summary-report')),
        warnIfMissed: false,
      );
      await tester.tap(
        find.byKey(const ValueKey('call-summary-block')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(opened, 1);
      expect(blocks, isEmpty);
      gate.complete(null);
      await tester.pumpAndSettle();
      // Usable again once the sheet is closed.
      await tester.tap(find.byKey(const ValueKey('call-summary-report')));
      await tester.pumpAndSettle();
      expect(opened, 2);
    });

    testWidgets('disabled while the rating is being sent', (tester) async {
      // Sending ends with the summary closing itself; a sheet opened in that
      // window would be popped with it.
      await pumpSummary(
        tester,
        state: CallSummarySubmitting(
          call: call,
          reason: null,
          stars: 4,
          skipping: false,
        ),
      );
      for (final key in ['call-summary-report', 'call-summary-block']) {
        final button = tester.widget<TextButton>(find.byKey(ValueKey(key)));
        expect(button.onPressed, isNull, reason: key);
      }
      await tester.tap(
        find.byKey(const ValueKey('call-summary-report')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(reports, isEmpty);
    });

    testWidgets('hidden while the final call is still loading', (tester) async {
      await pumpSummary(
        tester,
        state: CallSummaryRefreshing(call: call, reason: null),
      );
      expect(find.byKey(const ValueKey('call-summary-report')), findsNothing);
      expect(find.byKey(const ValueKey('call-summary-block')), findsNothing);
    });
  });

  group('history tile details', () {
    final call = callRecord(callJson(status: 'ended'));

    Future<void> pumpTile(
      WidgetTester tester, {
      VoidCallback? onReport,
      VoidCallback? onBlock,
    }) async {
      _ignoreTestFontOverflow();
      await pumpApp(
        tester,
        CallHistoryTile(
          call: call,
          onRemove: () {},
          onReport: onReport,
          onBlock: onBlock,
        ),
      );
      await tester.tap(find.byType(CallHistoryTile));
      await tester.pumpAndSettle();
    }

    testWidgets('exposes Report and Block and closes the dialog on tap', (
      tester,
    ) async {
      var reported = 0;
      var blocked = 0;
      await pumpTile(
        tester,
        onReport: () => reported++,
        onBlock: () => blocked++,
      );
      expect(find.byKey(const ValueKey('call-details-report')), findsOneWidget);
      expect(find.byKey(const ValueKey('call-details-block')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('call-details-report')));
      await tester.pumpAndSettle();
      expect((reported, blocked), (1, 0));
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('Block calls onBlock', (tester) async {
      var blocked = 0;
      await pumpTile(tester, onReport: () {}, onBlock: () => blocked++);
      await tester.tap(find.byKey(const ValueKey('call-details-block')));
      await tester.pumpAndSettle();
      expect(blocked, 1);
    });

    testWidgets('without callbacks the details show no safety actions', (
      tester,
    ) async {
      await pumpTile(tester);
      expect(find.byKey(const ValueKey('call-details-report')), findsNothing);
      expect(find.byKey(const ValueKey('call-details-block')), findsNothing);
    });
  });
}
