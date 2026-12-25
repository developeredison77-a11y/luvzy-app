import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/lifecycle/call_activity.dart';

void main() {
  test('reports only real flips of the in-progress value', () async {
    var active = false;
    final trigger = StreamController<int>.broadcast();
    final activity = CallActivity(
      inProgress: () => active,
      triggers: [trigger.stream],
      end: () {},
    );
    final seen = <bool>[];
    final subscription = activity.changes.listen(seen.add);
    addTearDown(() async {
      await subscription.cancel();
      await trigger.close();
    });

    trigger.add(1);
    await Future<void>.delayed(Duration.zero);
    expect(seen, isEmpty);

    active = true;
    expect(activity.isInProgress, isTrue);
    trigger.add(2);
    trigger.add(3);
    await Future<void>.delayed(Duration.zero);
    expect(seen, [true]);

    active = false;
    trigger.add(4);
    await Future<void>.delayed(Duration.zero);
    expect(seen, [true, false]);
  });

  test('endAll runs the end callback', () {
    var ended = 0;
    final activity = CallActivity(
      inProgress: () => true,
      triggers: const [],
      end: () => ended++,
    );
    activity.endAll();
    expect(ended, 1);
  });
}
