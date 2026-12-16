import '../../../domain/entities/call_record.dart';

/// Layout-only content for the call log loading skeleton: the page draws its
/// real rows with these calls and a `PageSkeleton` paints them as bones.
/// Nothing here is shown as content; it only gives the text the length real
/// text has. The photo is null, so no request is made.
abstract final class CallsPlaceholders {
  static const _names = ['Kavya Iyer', 'Meera', 'Diya', 'Ishita Rao'];
  static const _both = CallOptions(audio: true, video: true);

  /// The call at [index]: [receives] is the host's log (calls received),
  /// otherwise the caller's (calls placed). Every third one was not answered.
  static CallRecord call(int index, {required bool receives}) {
    final answered = index % 3 != 2;
    return CallRecord(
      id: -(index + 1),
      type: index.isEven ? CallType.video : CallType.audio,
      status: answered ? CallStatus.ended : CallStatus.missed,
      direction: receives ? 'incoming' : 'outgoing',
      peer: CallPeer(
        id: -(index + 1),
        name: _names[index % _names.length],
        callOptions: _both,
      ),
      rateCoinsPerMinute: 0,
      isBillable: false,
      billedMinutes: 0,
      coinsCharged: 0,
      durationSeconds: answered ? 45 : 0,
      // A date a few weeks back at 3:30 PM: "Nov 19, 3:30 PM" is the usual
      // one-line length ("Today, 11:30 AM" would wrap).
      createdAt: _at(index),
      answeredAt: answered ? DateTime.now() : null,
    );
  }

  static DateTime _at(int index) {
    final now = DateTime.now();
    return DateTime(
      now.year,
      now.month,
      now.day,
      15,
      30,
    ).subtract(Duration(days: 20 + index));
  }
}
