import 'package:flutter/material.dart';

import '../../../../safety/block/presentation/widgets/block_member_sheet.dart';
import '../../../../safety/domain/entities/blocked_member.dart';
import '../../../../safety/domain/entities/member_report.dart';
import '../../../../safety/report/presentation/widgets/report_member_sheet.dart';
import '../../../../safety/safety_module.dart';
import '../../../domain/entities/call_record.dart';
import '../../../live_call/presentation/widgets/call_visuals.dart';

/// Opens the safety module's report sheet (tests pass a fake).
typedef CallReportSheet =
    Future<ReportOutcome?> Function(BuildContext context, ReportTarget target);

/// Opens the safety module's block confirmation (tests pass a fake).
typedef CallBlockSheet =
    Future<BlockScope?> Function(BuildContext context, BlockTarget target);

/// Whether [call] names a member who can be reported or blocked.
bool canReportCallPeer(CallRecord call) => call.peer.id > 0;

/// Reports the other member of [call] through the existing report sheet.
Future<void> reportCallPeer(
  BuildContext context,
  CallRecord call, {
  CallReportSheet sheet = SafetySheets.report,
}) async {
  await sheet(
    context,
    ReportTarget(
      userId: call.peer.id,
      name: callPeerName(context, call.peer.name),
      source: ReportSource.call,
      callId: call.id,
    ),
  );
}

/// Blocks the other member of [call] through the existing block sheet, which
/// asks for confirmation first.
Future<void> blockCallPeer(
  BuildContext context,
  CallRecord call, {
  CallBlockSheet sheet = SafetySheets.block,
}) async {
  await sheet(
    context,
    BlockTarget(
      userId: call.peer.id,
      name: callPeerName(context, call.peer.name),
    ),
  );
}
