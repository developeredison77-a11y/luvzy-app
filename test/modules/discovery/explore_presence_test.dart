// Live presence patches (`member.page.updated` with `members`) on the loaded
// rows of Explore, Online now, Matches and Liked you.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_bloc.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_state.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_bloc.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_event.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

const _perPage = 24;

/// The server says these members' presence changed.
void _push(ModuleTestKit kit, Map<int, bool> members) =>
    kit.socket.eventController.add(
      ReverbEvent(
        channel: 'private-App.Models.User.1',
        event: 'member.page.updated',
        data: {
          'resources': ['presence'],
          'members': [
            for (final entry in members.entries)
              {'id': entry.key, 'online': entry.value},
          ],
        },
      ),
    );

/// Lets a pushed update pass the hub's debounce and reach the bloc.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 60));

void main() {
  for (final role in const ['boy', 'girl']) {
    group('explore presence ($role viewer)', () {
      late ModuleTestKit kit;
      late DiscoveryKit discovery;
      late ExploreBloc bloc;
      late List<int> ids;
      late bool online;
      late List<ExploreState> emitted;
      late StreamSubscription<ExploreState> sub;

      setUp(() {
        kit = ModuleTestKit();
        discovery = DiscoveryKit(kit, role: role);
        ids = [for (var i = 1; i <= 60; i++) i];
        online = false;
        kit.adapter.on('GET', '/home/explore', (request) {
          final page = int.parse(request.uri.queryParameters['page'] ?? '1');
          final slice = ids.skip((page - 1) * _perPage).take(_perPage);
          return FakeResponse.json(
            200,
            pageJson(
              [
                for (final id in slice)
                  memberJson(id, 'Member $id', online: online),
              ],
              page: page,
              last: (ids.length / _perPage).ceil(),
              total: ids.length,
            ),
          );
        });
      });

      tearDown(() async {
        await sub.cancel();
        await bloc.close();
        await discovery.dispose();
        await kit.dispose();
      });

      Future<ExploreLoaded> loaded(bool Function(ExploreLoaded) test) async {
        final now = bloc.state;
        if (now is ExploreLoaded && test(now)) return now;
        return await bloc.stream.firstWhere(
              (s) => s is ExploreLoaded && test(s),
            )
            as ExploreLoaded;
      }

      /// Starts [scope] and loads [pages] pages.
      Future<void> open(ExploreScope scope, {int pages = 2}) async {
        bloc = discovery.exploreBloc(scope);
        emitted = [];
        sub = bloc.stream.listen(emitted.add);
        bloc.add(const ExploreStarted());
        await loaded((s) => !s.loadingMore && s.items.isNotEmpty);
        for (var page = 2; page <= pages; page++) {
          bloc.add(const ExploreLoadMoreRequested());
          await loaded((s) => s.items.length == page * _perPage);
        }
      }

      test('a patch updates a row past page one, others stay', () async {
        await open(ExploreScope.all);
        final before = (bloc.state as ExploreLoaded).items;
        expect(before, hasLength(48));
        emitted.clear();
        _push(kit, {30: true});
        final state = await loaded((s) => s.items[29].online);
        expect(state.items.where((m) => m.online).map((m) => m.id), [30]);
        expect(state.items, hasLength(48));
        expect(state.items[29].name, 'Member 30');
        expect(state.items[29].verified, isTrue);
        expect(state.hasMore, isTrue);
        expect(emitted, hasLength(1));
        // Only the patched row is a new object.
        expect(identical(state.items[0], before[0]), isTrue);
        expect(identical(state.items[29], before[29]), isFalse);
      });

      test('Explore keeps a member who goes offline, flag updated', () async {
        online = true;
        await open(ExploreScope.all);
        _push(kit, {5: false});
        final state = await loaded((s) => !s.items[4].online);
        expect(state.items, hasLength(48));
        expect(state.items.where((m) => !m.online).map((m) => m.id), [5]);
        expect(state.total, 60);
      });

      test('unknown ids and unchanged values emit nothing', () async {
        await open(ExploreScope.all);
        emitted.clear();
        // 999 is not loaded; 30 is loaded but already offline; 55 is on a
        // page that is not loaded.
        _push(kit, {999: true, 30: false, 55: true});
        await _settle();
        expect(emitted, isEmpty);
        // The same patch twice (hint plus patch) changes the row once.
        _push(kit, {30: true});
        await loaded((s) => s.items[29].online);
        _push(kit, {30: true});
        await _settle();
        expect(emitted, hasLength(1));
      });

      test('the last value in a batch wins', () async {
        await open(ExploreScope.all);
        emitted.clear();
        _push(kit, {7: true});
        _push(kit, {7: false});
        await _settle();
        expect((bloc.state as ExploreLoaded).items[6].online, isFalse);
      });

      test('Online now drops a member who went offline', () async {
        online = true;
        await open(ExploreScope.onlineNow);
        int pageTwo() => kit.adapter
            .sent('GET', '/home/explore')
            .where((r) => r.uri.queryParameters['page'] == '2')
            .length;
        final before = pageTwo();
        // The server list shrank too, as it does for a real change.
        ids.remove(5);
        emitted.clear();
        _push(kit, {5: false});
        final state = await loaded((s) => s.items.length == 47);
        expect(state.items.map((m) => m.id).contains(5), isFalse);
        expect(state.items.first.id, 1);
        expect(state.items.last.id, 48);
        expect(state.total, 59);
        expect(state.items.every((m) => m.online), isTrue);
        expect(emitted, isNotEmpty);
        // Page 2 is asked again, the overlap is dropped and the freed slot
        // is filled once.
        bloc.add(const ExploreLoadMoreRequested());
        final next = await loaded((s) => s.items.last.id == 49);
        expect(next.items.map((m) => m.id), [
          for (var i = 1; i <= 49; i++)
            if (i != 5) i,
        ]);
        expect(pageTwo(), before + 1);
      });

      test('Online now does not add a member who came online', () async {
        online = true;
        await open(ExploreScope.onlineNow);
        emitted.clear();
        _push(kit, {500: true, 55: true});
        await _settle();
        expect(emitted, isEmpty);
        expect((bloc.state as ExploreLoaded).items, hasLength(48));
      });

      test('Explore "Online now" scope drops offline members too', () async {
        online = true;
        await open(ExploreScope.online, pages: 1);
        _push(kit, {2: false, 3: false});
        final state = await loaded((s) => s.items.length == 22);
        expect(state.total, 58);
      });

      test('Matches keeps the row and updates the flag', () async {
        online = true;
        await open(ExploreScope.mutual, pages: 1);
        _push(kit, {2: false});
        final state = await loaded((s) => !s.items[1].online);
        expect(state.items, hasLength(24));
      });

      test('a patch before the list loads is ignored', () async {
        bloc = discovery.exploreBloc();
        emitted = [];
        sub = bloc.stream.listen(emitted.add);
        bloc.add(const ExploreStarted());
        _push(kit, {1: true});
        await loaded((s) => s.items.isNotEmpty);
        await _settle();
        expect((bloc.state as ExploreLoaded).items.first.online, isFalse);
      });

      test('closing the bloc cancels the presence subscription', () async {
        await open(ExploreScope.all, pages: 1);
        await bloc.close();
        // No throw from a late event on a closed bloc.
        _push(kit, {1: true});
        await _settle();
      });
    });

    group('liked-you presence ($role viewer)', () {
      late ModuleTestKit kit;
      late DiscoveryKit discovery;
      late LikesBloc bloc;
      late List<LikesState> emitted;
      late StreamSubscription<LikesState> sub;

      setUp(() async {
        kit = ModuleTestKit();
        discovery = DiscoveryKit(kit, role: role);
        final ids = [for (var i = 1; i <= 60; i++) i];
        kit.adapter.on('GET', '/home/likes-received', (request) {
          final page = int.parse(request.uri.queryParameters['page'] ?? '1');
          final slice = ids.skip((page - 1) * _perPage).take(_perPage);
          return FakeResponse.json(
            200,
            pageJson(
              [for (final id in slice) likeJson(id, 'Member $id')],
              page: page,
              last: (ids.length / _perPage).ceil(),
              total: ids.length,
            ),
          );
        });
        bloc = discovery.likesBloc();
        emitted = [];
        sub = bloc.stream.listen(emitted.add);
        bloc.add(const LikesStarted());
        await bloc.stream.firstWhere((s) => s is LikesLoaded);
        bloc.add(const LikesLoadMoreRequested());
        await bloc.stream.firstWhere(
          (s) => s is LikesLoaded && s.items.length == 48,
        );
      });

      tearDown(() async {
        await sub.cancel();
        await bloc.close();
        await discovery.dispose();
        await kit.dispose();
      });

      test('a patch updates a row past page one', () async {
        emitted.clear();
        _push(kit, {30: true});
        final state =
            await bloc.stream.firstWhere(
                  (s) => s is LikesLoaded && s.items[29].profile.online,
                )
                as LikesLoaded;
        expect(state.items.where((l) => l.profile.online), hasLength(1));
        expect(state.items[29].profile.id, 30);
        expect(state.items[29].likedYou, isTrue);
        expect(state.items, hasLength(48));
        expect(state.hasMore, isTrue);
        expect(emitted, hasLength(1));
      });

      test('unknown ids and unchanged values emit nothing', () async {
        emitted.clear();
        _push(kit, {999: true, 30: false});
        await _settle();
        expect(emitted, isEmpty);
      });

      test('going offline keeps the row', () async {
        _push(kit, {4: true});
        await bloc.stream.firstWhere(
          (s) => s is LikesLoaded && s.items[3].profile.online,
        );
        _push(kit, {4: false});
        final state =
            await bloc.stream.firstWhere(
                  (s) => s is LikesLoaded && !s.items[3].profile.online,
                )
                as LikesLoaded;
        expect(state.items, hasLength(48));
        expect(state.total, 60);
      });
    });
  }
}
