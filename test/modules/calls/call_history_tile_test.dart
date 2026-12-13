// Pure functions behind the call log rows: the call kind, the relative time
// label and the duration chip text.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/widgets/call_history_tile.dart';

import '../../fakes/calls/call_harness.dart';

const _answeredAt = '2026-11-19T10:00:05+00:00';

/// Newer ICU data puts a narrow no-break space before AM/PM: compare plain.
String _label(DateTime at, DateTime now) =>
    callTimeLabel(at, now).replaceAll(RegExp('[\u202f\u00a0]'), ' ');

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  group('callKindOf', () {
    test('an unanswered ended outgoing call is missed', () {
      final call = callRecord(callJson(status: 'ended'));
      expect(callKindOf(call), CallKind.missed);
    });

    test('an unanswered ended incoming call is missed', () {
      final call = callRecord(callJson(status: 'ended', direction: 'incoming'));
      expect(callKindOf(call), CallKind.missed);
    });

    test('unanswered rejected, cancelled and failed calls are missed', () {
      for (final status in ['rejected', 'cancelled', 'failed']) {
        for (final direction in ['incoming', 'outgoing']) {
          final call = callRecord(
            callJson(status: status, direction: direction),
          );
          expect(
            callKindOf(call),
            CallKind.missed,
            reason: '$status $direction',
          );
        }
      }
    });

    test('an answered ended outgoing call is outgoing', () {
      final call = callRecord(
        callJson(status: 'ended', duration: 60)..['answered_at'] = _answeredAt,
      );
      expect(callKindOf(call), CallKind.outgoing);
    });

    test('an answered ended incoming call is incoming', () {
      final call = callRecord(
        callJson(status: 'ended', direction: 'incoming', duration: 60)
          ..['answered_at'] = _answeredAt,
      );
      expect(callKindOf(call), CallKind.incoming);
    });

    test('a ringing outgoing call stays outgoing', () {
      expect(callKindOf(callRecord(callJson())), CallKind.outgoing);
    });

    test('a ringing incoming call stays incoming', () {
      final call = callRecord(callJson(direction: 'incoming'));
      expect(callKindOf(call), CallKind.incoming);
    });

    test('an ongoing call keeps its direction', () {
      expect(
        callKindOf(callRecord(callJson(status: 'ongoing'))),
        CallKind.outgoing,
      );
      expect(
        callKindOf(
          callRecord(callJson(status: 'ongoing', direction: 'incoming')),
        ),
        CallKind.incoming,
      );
    });
  });

  group('callTimeLabel', () {
    // Local time, so the day maths match the label's own toLocal().
    final now = DateTime(2026, 12, 9, 15, 0);

    test('under a minute is Just now', () {
      expect(
        _label(now.subtract(const Duration(seconds: 30)), now),
        'Just now',
      );
    });

    test('minutes ago', () {
      expect(
        _label(now.subtract(const Duration(minutes: 12)), now),
        '12 min ago',
      );
    });

    test('one hour ago is singular, two hours plural', () {
      expect(_label(now.subtract(const Duration(hours: 1)), now), '1 hour ago');
      expect(
        _label(now.subtract(const Duration(hours: 2)), now),
        '2 hours ago',
      );
    });

    test('same day but over 3 hours is Today, time', () {
      expect(
        _label(now.subtract(const Duration(hours: 5)), now),
        'Today, 10:00 AM',
      );
    });

    test('the previous day is Yesterday, time', () {
      expect(_label(DateTime(2026, 12, 8, 20, 45), now), 'Yesterday, 8:45 PM');
    });

    test('yesterday evening is Yesterday even under 24 h ago', () {
      final afternoon = DateTime(2026, 12, 10, 14, 0);
      expect(
        _label(DateTime(2026, 12, 9, 20, 0), afternoon),
        'Yesterday, 8:00 PM',
      );
    });

    test('earlier this year is MMM d, h:mm a', () {
      expect(_label(DateTime(2026, 11, 5, 20, 45), now), 'Nov 5, 8:45 PM');
    });

    test('a previous year shows the year', () {
      final label = _label(DateTime(2025, 12, 5, 20, 45), now);
      expect(label, contains('2025'));
      expect(label, 'Dec 5, 2025');
    });

    test('a time in the future falls back to a dated label, not minutes', () {
      final label = _label(now.add(const Duration(minutes: 5)), now);
      expect(label, isNot(contains('ago')));
    });
  });

  group('callDurationLabel', () {
    test('seconds', () {
      expect(callDurationLabel(0), '0s');
      expect(callDurationLabel(45), '45s');
      expect(callDurationLabel(59), '59s');
    });

    test('minutes and seconds', () {
      expect(callDurationLabel(60), '1m 0s');
      expect(callDurationLabel(135), '2m 15s');
      expect(callDurationLabel(3599), '59m 59s');
    });

    test('hours and minutes', () {
      expect(callDurationLabel(3600), '1h 0m');
      expect(callDurationLabel(3900), '1h 5m');
    });

    test('negative is 0s', () {
      expect(callDurationLabel(-5), '0s');
    });
  });
}
