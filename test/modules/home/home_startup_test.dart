// Home start-up: the page builds from the account the gate already holds and
// never reads the heavy `GET /home` details.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_event.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_state.dart';

import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/home/home_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  for (final role in ['boy', 'girl']) {
    test('$role: Home reads the cached account and never /home', () async {
      final kit = ModuleTestKit();
      final discovery = DiscoveryKit(kit, role: role);
      final home = HomeKit(kit, role: role);
      final bloc = home.homeBloc();
      addTearDown(() async {
        await bloc.close();
        await home.dispose();
        await discovery.dispose();
        await kit.dispose();
      });
      // The auth gate already fetched the account.
      await home.shell.profile.auth.currentAccount(refresh: true);
      expect(kit.adapter.sent('GET', '/auth/me'), hasLength(1));

      final loaded = bloc.stream.firstWhere((s) => s is HomeLoaded);
      bloc.add(const HomeStarted());
      final state = await loaded as HomeLoaded;
      expect(state.profile.role, role);
      expect(state.profile.name, 'Asha Rao');
      expect(kit.adapter.sent('GET', '/auth/me'), hasLength(1));
      expect(kit.adapter.sent('GET', '/home'), isEmpty);
    });
  }

  test('a realtime profile change refreshes the account, not /home', () async {
    final kit = ModuleTestKit();
    final discovery = DiscoveryKit(kit);
    final home = HomeKit(kit);
    final bloc = home.homeBloc();
    addTearDown(() async {
      await bloc.close();
      await home.dispose();
      await discovery.dispose();
      await kit.dispose();
    });
    await home.shell.profile.auth.currentAccount(refresh: true);
    final loaded = bloc.stream.firstWhere((s) => s is HomeLoaded);
    bloc.add(const HomeStarted());
    await loaded;
    bloc.add(const HomeProfileRefreshRequested());
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (kit.adapter.sent('GET', '/auth/me').length < 2 &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(kit.adapter.sent('GET', '/auth/me'), hasLength(2));
    expect(kit.adapter.sent('GET', '/home'), isEmpty);
  });
}
