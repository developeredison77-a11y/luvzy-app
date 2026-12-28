// The safety (shield) button of a running call: Report and Block open in
// sheets over the call; Back closes a sheet only, and an ended call closes
// the sheet before the usual end.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/call_dock/presentation/bloc/call_dock_state.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/widgets/call_summary_view.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';
import 'package:luvzy_app/modules/safety/block/presentation/widgets/block_member_sheet.dart';
import 'package:luvzy_app/modules/safety/domain/entities/member_report.dart';
import 'package:luvzy_app/modules/safety/report/presentation/widgets/report_member_sheet.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/calls/call_widgets.dart';

void main() {
  final reports = <ReportTarget>[];
  final blocks = <BlockTarget>[];

  setUp(() {
    reports.clear();
    blocks.clear();
  });

  LiveCallPage page() => LiveCallPage(
    reportSheet: (context, target) {
      reports.add(target);
      return showModalBottomSheet<ReportOutcome>(
        context: context,
        builder: (_) => const Text('report sheet'),
      );
    },
    blockSheet: (context, target) async {
      blocks.add(target);
      return null;
    },
  );

  Future<ScriptedActiveCallBloc> pump(WidgetTester tester) =>
      pumpLive(tester, scriptedState(), page: page());

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('call-safety')));
    await tester.pumpAndSettle();
  }

  testWidgets('Report opens over the call with the call as source', (
    tester,
  ) async {
    final call = await pump(tester);
    await openMenu(tester);
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.text('report sheet'), findsOneWidget);
    expect(reports.single.userId, 9);
    expect(reports.single.source, ReportSource.call);
    expect(reports.single.callId, 5);
    expect(call.state.isActive, isTrue);
  });

  testWidgets('Back closes the sheet only: no end, no minimize', (
    tester,
  ) async {
    final call = await pump(tester);
    await openMenu(tester);
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('report sheet'), findsNothing);
    expect(find.byType(LiveCallPage), findsOneWidget);
    expect(call.events.whereType<ActiveCallHangUpRequested>(), isEmpty);
    expect(call.harness.dockBloc.state, isA<CallDockScreenShown>());
    expect(call.state.isActive, isTrue);
  });

  testWidgets('Back on the safety menu closes the menu only', (tester) async {
    final call = await pump(tester);
    await openMenu(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Report'), findsNothing);
    expect(find.byType(LiveCallPage), findsOneWidget);
    expect(call.events.whereType<ActiveCallHangUpRequested>(), isEmpty);
    expect(call.harness.dockBloc.state, isA<CallDockScreenShown>());
    expect(call.state.isActive, isTrue);
  });

  testWidgets('the call ending closes the sheet, then ends as usual', (
    tester,
  ) async {
    final call = await pump(tester);
    await openMenu(tester);
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();

    call.show(
      ActiveCallEnded(
        reason: CallEndReason.peerEnded,
        call: callRecord(
          callJson(status: 'ended', answered: true, duration: 30),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('report sheet'), findsNothing);
    expect(find.byType(CallSummaryView), findsOneWidget);
  });

  testWidgets('Block asks the block sheet for the peer', (tester) async {
    final call = await pump(tester);
    await openMenu(tester);
    await tester.tap(find.text('Block'));
    await tester.pumpAndSettle();
    expect(blocks.single.userId, 9);
    expect(call.events.whereType<ActiveCallHangUpRequested>(), isEmpty);
  });
}
