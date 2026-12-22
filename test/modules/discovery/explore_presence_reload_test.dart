// A batch that only reports a member's presence change (the member's own
// `presence` hint with `members`, or the shared members-channel fan-out of
// `presence`, `explore`, `calls`, `home`) must not reload Explore's first
// page: the presence patch already updates the cards. Any other hint still
// reloads; the online-only lists still reload, because a member who just came
// online is not in their loaded rows.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_bloc.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

const _own = 'private-App.Models.User.1';
const _shared = 'private-App.Members.boy';

void main() {
  late ModuleTestKit kit;
  late DiscoveryKit discovery;
  late ExploreBloc bloc;

  setUp(() {
    kit = ModuleTestKit();
    discovery = DiscoveryKit(kit);
    kit.adapter.on(
      'GET',
      '/home/explore',
      (request) => FakeResponse.json(
        200,
        pageJson([
          for (var id = 1; id <= 3; id++) memberJson(id, 'Member $id'),
        ], total: 3),
      ),
    );
  });

  tearDown(() async {
    await bloc.close();
    await discovery.dispose();
    await kit.dispose();
  });

  int loads() => kit.adapter.sent('GET', '/home/explore').length;

  Future<void> open(ExploreScope scope) async {
    bloc = discovery.exploreBloc(scope)..add(const ExploreStarted());
    await bloc.stream.firstWhere((s) => s is ExploreLoaded);
  }

  void hint(
    String channel,
    List<String> resources, {
    Map<int, bool> members = const {},
  }) => kit.socket.eventController.add(
    ReverbEvent(
      channel: channel,
      event: 'member.page.updated',
      data: {
        'resources': resources,
        if (members.isNotEmpty)
          'members': [
            for (final e in members.entries) {'id': e.key, 'online': e.value},
          ],
      },
    ),
  );

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 80));

  test(
    'the member presence hint patches the card and does not reload',
    () async {
      await open(ExploreScope.all);
      expect(loads(), 1);
      hint(_own, ['presence'], members: {2: true});
      await settle();
      expect(loads(), 1, reason: 'no first-page reload');
      final items = (bloc.state as ExploreLoaded).items;
      expect(items.firstWhere((m) => m.id == 2).online, isTrue);
    },
  );

  test('the shared-channel presence fan-out does not reload', () async {
    await open(ExploreScope.all);
    hint(_shared, ['presence', 'explore', 'calls', 'home']);
    await settle();
    expect(loads(), 1);
  });

  test('a non-presence hint still reloads', () async {
    await open(ExploreScope.all);
    hint(_shared, ['explore']);
    await settle();
    expect(loads(), 2);
    hint(_own, ['profiles', 'explore']);
    await settle();
    expect(loads(), 3);
  });

  test('presence mixed with another change still reloads', () async {
    await open(ExploreScope.all);
    hint(_shared, ['presence', 'explore', 'calls', 'home']);
    hint(_shared, ['profile', 'explore']);
    await settle();
    expect(loads(), 2, reason: 'one batch, one reload');
  });

  test('a reconnect still reloads', () async {
    await open(ExploreScope.all);
    kit.socket.reconnectedController.add(null);
    await settle();
    expect(loads(), 2);
  });

  test('Online now still reloads on a presence hint', () async {
    await open(ExploreScope.online);
    hint(_shared, ['presence', 'explore', 'calls', 'home']);
    await settle();
    expect(loads(), 2);
  });
}
