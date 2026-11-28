import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/features/profile/domain/entities/demo_state.dart';
import 'package:luvzy_app/features/profile/domain/repositories/demo_repository.dart';
import 'package:luvzy_app/features/profile/presentation/state/demo_controller.dart';

class _MemoryRepository implements DemoRepository {
  DemoState? data;
  @override
  Future<void> clear() async => data = null;
  @override
  Future<DemoState?> load() async => data;
  @override
  Future<void> save(DemoState value) async => data = value;
}

void main() {
  test('state JSON round-trips account role and settings', () {
    final state = DemoState.initial().copyWith(
      signedIn: true,
      role: DemoRole.girl,
      name: 'Asha',
      city: 'Pune',
      contact: '9876543210',
    );
    final decoded = DemoState.fromJson(state.toJson());
    expect(decoded.signedIn, isTrue);
    expect(decoded.role, DemoRole.girl);
    expect(decoded.name, 'Asha');
    expect(decoded.city, 'Pune');
    expect(state.toJson().containsKey('contact'), isFalse);
    expect(decoded.contact, isEmpty);
  });

  test('older saved state with removed sample fields still loads', () {
    final decoded = DemoState.fromJson({
      'signedIn': true,
      'role': 'boy',
      'likes': [1, 2],
      'matches': [1],
      'walletCoins': 735,
      'blocked': [4],
      'reports': [9],
      'settings': {'quiet': true},
    });
    expect(decoded.signedIn, isTrue);
    expect(decoded.settings['quiet'], isTrue);
    expect(decoded.settings['notifications'], isTrue);
  });

  test('server account data is mirrored locally and persisted', () async {
    final repository = _MemoryRepository();
    final container = ProviderContainer(
      overrides: [demoRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(demoControllerProvider.notifier);
    controller.syncAccount(role: DemoRole.girl, name: ' Asha ', city: 'Pune');
    final state = container.read(demoControllerProvider);
    expect(state.role, DemoRole.girl);
    expect(state.name, 'Asha');
    expect(state.city, 'Pune');
    await Future<void>.delayed(Duration.zero);
    expect(repository.data?.city, 'Pune');
  });

  test('local discoverability and notification preferences persist', () async {
    final repository = _MemoryRepository();
    final container = ProviderContainer(
      overrides: [demoRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(demoControllerProvider.notifier);
    controller.toggleSetting('discoverable');
    controller.toggleSetting('notifications');
    controller.toggleSetting('quiet');
    final updated = container.read(demoControllerProvider).settings;
    expect(updated['discoverable'], isFalse);
    expect(updated['notifications'], isFalse);
    expect(updated['quiet'], isTrue);
    expect(
      container.read(demoControllerProvider).notificationBadgesVisible,
      isFalse,
    );
    await Future<void>.delayed(Duration.zero);
    expect(repository.data?.settings, updated);
  });
}
