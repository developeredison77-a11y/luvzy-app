// Call watchers wake only for hints on the member's own channel: another
// member's presence change on the shared members channel (it fans out
// `presence`, `explore`, `calls` and `home`) must not reload call history.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';

import '../../fakes/calls/call_harness.dart';

const _own = 'private-App.Models.User.1';
const _shared = 'private-App.Members.boy';

ReverbEvent _hint(String channel, List<String> resources) => ReverbEvent(
  channel: channel,
  event: 'member.page.updated',
  data: {'resources': resources},
);

void main() {
  late CallHarness h;

  setUp(() async {
    h = CallHarness();
    await h.hub.start(userId: 1, role: 'boy', membersChannel: true);
  });

  tearDown(() => h.dispose());

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 350));

  test('a girl presence hint on the shared channel does not reload call '
      'history, an own-channel calls hint does', () async {
    var changes = 0;
    final sub = h.repository.watchChanges().listen((_) => changes++);

    h.reverb.eventController.add(
      _hint(_shared, ['presence', 'explore', 'calls', 'home']),
    );
    await settle();
    expect(changes, 0);

    h.reverb.eventController.add(_hint(_own, ['calls']));
    await settle();
    expect(changes, 1);

    h.reverb.reconnectedController.add(null);
    await settle();
    expect(changes, 2, reason: 'a reconnect still refreshes');
    await sub.cancel();
  });

  test('isLive follows the socket', () {
    h.reverb.running = false;
    expect(h.repository.isLive, isFalse);
    h.reverb.running = true;
    expect(h.repository.isLive, isTrue);
  });
}
