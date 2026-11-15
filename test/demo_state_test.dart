import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/features/profile/domain/repositories/demo_repository.dart';
import 'package:luvzy_app/features/profile/presentation/state/demo_controller.dart';
import 'package:luvzy_app/features/profile/domain/entities/demo_state.dart';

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
  test(
    'state JSON round-trips account role, lists, settings and wallet balances',
    () {
      final state = DemoState.initial().copyWith(
        signedIn: true,
        role: DemoRole.girl,
        walletCoins: 735,
        sentInterests: [3, 5],
        contact: '9876543210',
      );
      final decoded = DemoState.fromJson(state.toJson());
      expect(decoded.signedIn, isTrue);
      expect(decoded.role, DemoRole.girl);
      expect(decoded.walletCoins, 735);
      expect(decoded.sentInterests, [3, 5]);
      expect(decoded.withdrawalAvailable, 4612.5);
      expect(state.toJson().containsKey('contact'), isFalse);
      expect(decoded.contact, isEmpty);
    },
  );

  test('role restrictions and local withdrawal checks stay coherent', () async {
    final repository = _MemoryRepository();
    final container = ProviderContainer(
      overrides: [demoRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(demoControllerProvider.notifier);
    controller.signIn(role: DemoRole.girl);
    expect(controller.availablePeople.map((person) => person.id), [3, 5, 7]);
    expect(controller.canCall, isFalse);
    controller.toggleInterest(3);
    expect(container.read(demoControllerProvider).sentInterests, [3]);
    final error = controller.requestWithdrawal(
      amount: 500,
      method: 'Demo UPI',
      acknowledged: true,
    );
    expect(error, isEmpty);
    expect(
      container.read(demoControllerProvider).withdrawals.single.status,
      'Pending review',
    );
    expect(controller.withdrawalEligibility(), contains('already pending'));
  });

  test('call rates and insufficient balance do not go negative', () async {
    final container = ProviderContainer(
      overrides: [
        demoRepositoryProvider.overrideWithValue(_MemoryRepository()),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(demoControllerProvider.notifier);
    expect(controller.callRate(4), 120);
    expect(controller.chargeCallMinute(70), isTrue);
    expect(container.read(demoControllerProvider).walletCoins, 250);
  });

  test('boy likes use only the configured fixture matches', () async {
    final repository = _MemoryRepository();
    final container = ProviderContainer(
      overrides: [demoRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(demoControllerProvider.notifier);
    controller.signIn(role: DemoRole.boy);
    expect(controller.availablePeople.map((person) => person.id).toList(), [
      1,
      2,
      4,
      6,
      8,
    ]);
    expect(controller.like(1), isTrue);
    expect(controller.like(2), isFalse);
    expect(container.read(demoControllerProvider).matches, [1]);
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
