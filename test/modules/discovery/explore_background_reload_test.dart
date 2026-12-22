// Explore does not reload on realtime hints while the app is in the
// background: it marks the list stale and merges the first page once when the
// app comes back (only if a hint arrived meanwhile).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_bloc.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

const _own = 'private-App.Models.User.1';

void main() {
  late ModuleTestKit kit;
  late DiscoveryKit discovery;
  late AppLifecycle lifecycle;
  late ExploreBloc bloc;
  var pending = false;

  setUp(() {
    kit = ModuleTestKit();
    discovery = DiscoveryKit(kit);
    lifecycle = AppLifecycle();
    pending = false;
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
    lifecycle.dispose();
    await discovery.dispose();
    await kit.dispose();
  });

  int loads() => kit.adapter.sent('GET', '/home/explore').length;

  Future<void> open([ExploreScope scope = ExploreScope.all]) async {
    bloc = discovery.exploreBloc(scope, lifecycle, () => pending)..add(const ExploreStarted());
    await bloc.stream.firstWhere((s) => s is ExploreLoaded);
  }

  void hint(List<String> resources, {Map<int, bool> members = const {}}) =>
      kit.socket.eventController.add(
        ReverbEvent(
          channel: _own,
          event: 'member.page.updated',
          data: {
            'resources': resources,
            if (members.isNotEmpty)
              'members': [
                for (final e in members.entries)
                  {'id': e.key, 'online': e.value},
              ],
          },
        ),
      );

  void background() =>
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
  void foreground() =>
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 80));

  test('a hint in the foreground reloads at once (unchanged)', () async {
    await open();
    hint(['explore']);
    await settle();
    expect(loads(), 2);
  });

  test(
    'hints in the background reload nothing; coming back reloads once',
    () async {
      await open();
      background();
      hint(['explore']);
      hint(['profiles', 'explore']);
      await settle();
      hint(['home']);
      await settle();
      expect(loads(), 1, reason: 'held in the background');
      foreground();
      await settle();
      expect(loads(), 2, reason: 'one reload for all the hints');
    },
  );

  test('no hint, no reload on resume', () async {
    await open();
    background();
    await settle();
    foreground();
    background();
    foreground();
    await settle();
    expect(loads(), 1);
  });

  test(
    'a presence-only patch still applies in the background (no request)',
    () async {
      await open();
      background();
      hint(['presence'], members: {2: true});
      await settle();
      final items = (bloc.state as ExploreLoaded).items;
      expect(items.firstWhere((m) => m.id == 2).online, isTrue);
      expect(loads(), 1);
      foreground();
      await settle();
      expect(loads(), 1, reason: 'presence alone does not make the list stale');
    },
  );

  test('the online-only list holds its presence reload too', () async {
    await open(ExploreScope.onlineNow);
    background();
    hint(['presence'], members: {2: true});
    await settle();
    expect(loads(), 1);
    foreground();
    await settle();
    expect(loads(), 2);
  });

  test('a second resume does not reload again; hints are live again', () async {
    await open();
    background();
    hint(['explore']);
    await settle();
    foreground();
    await settle();
    expect(loads(), 2);
    foreground();
    background();
    foreground();
    await settle();
    expect(loads(), 2);
    hint(['explore']);
    await settle();
    expect(loads(), 3);
  });

  test('resume after the hub stopped: no reload until the announced '
      'reconnect, then exactly one', () async {
    await open();
    background();
    hint(['explore']);
    await settle();
    pending = true; // the hub closed the socket: a reconnect is announced
    foreground();
    await settle();
    expect(loads(), 1, reason: 'the reconnect will do it');
    pending = false;
    kit.socket.reconnectedController.add(null);
    await settle();
    expect(loads(), 2, reason: 'one reload, not two');
    await settle();
    expect(loads(), 2);
  });

  test('the reconnect never comes: the next hint reloads and clears the '
      'stale mark', () async {
    await open();
    background();
    hint(['explore']);
    await settle();
    pending = true; // the hub closed the socket: a reconnect is announced
    foreground();
    await settle();
    expect(loads(), 1);
    hint(['explore']);
    await settle();
    expect(loads(), 2);
    pending = false;
    background();
    foreground();
    await settle();
    expect(loads(), 2);
  });

  test('realtime that never opened (no reopen pending): a stale list '
      'still reloads once on resume', () async {
    await open();
    expect(kit.socket.running, isFalse);
    background();
    hint(['explore']);
    await settle();
    foreground();
    await settle();
    expect(loads(), 2);
  });

  test('closing while in the background is safe', () async {
    await open();
    background();
    hint(['explore']);
    await bloc.close();
    foreground();
    await settle();
    expect(loads(), 1);
  });
}
