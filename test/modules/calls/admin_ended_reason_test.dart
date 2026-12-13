import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/widgets/call_messages.dart';

CallRecord _call(CallStatus status, {DateTime? answeredAt}) => CallRecord(
  id: 1,
  type: CallType.audio,
  status: status,
  direction: 'outgoing',
  peer: const CallPeer(id: 2, name: 'Asha'),
  rateCoinsPerMinute: 10,
  isBillable: true,
  billedMinutes: 0,
  coinsCharged: 0,
  durationSeconds: 0,
  answeredAt: answeredAt,
  endReason: 'admin_ended',
);

void main() {
  test('admin_ended maps to adminEnded for a ringing (failed) call', () {
    expect(
      ActiveCallBloc.endReasonOf(_call(CallStatus.failed)),
      CallEndReason.adminEnded,
    );
  });

  test('admin_ended maps to adminEnded for an ongoing (ended) call', () {
    expect(
      ActiveCallBloc.endReasonOf(
        _call(CallStatus.ended, answeredAt: DateTime(2026)),
      ),
      CallEndReason.adminEnded,
    );
  });

  test('adminEnded shows the neutral support sentence', () {
    expect(
      appText.callEndMessage(CallEndReason.adminEnded, null),
      'This call was ended by LUVZY support.',
    );
  });
}
