import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';
import 'package:luvzy_app/modules/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:luvzy_app/modules/wallet/data/repositories/wallet_repository_impl.dart';

import '../../fakes/support/module_test_kit.dart';

void main() {
  test('watchChanges ignores shared-channel hints, not own ones', () async {
    final kit = ModuleTestKit();
    addTearDown(kit.dispose);
    final repository = WalletRepositoryImpl(
      WalletRemoteDataSource(kit.api),
      kit.hub,
    );
    await kit.hub.start(userId: 1, role: 'boy', membersChannel: true);
    var changes = 0;
    final subscription = repository.watchChanges().listen((_) => changes++);
    addTearDown(subscription.cancel);
    kit.socket.eventController.add(
      const ReverbEvent(
        channel: 'private-App.Members.boy',
        event: 'member.page.updated',
        data: {
          'resources': ['calls', 'wallet'],
        },
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(changes, 0);
    kit.pushUpdate(['wallet']);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(changes, 1);
  });
}
