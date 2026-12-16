import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';
import 'package:luvzy_app/modules/host_plans/data/datasources/host_plans_remote_data_source.dart';
import 'package:luvzy_app/modules/host_plans/data/repositories/host_plans_repository_impl.dart';

import '../../fakes/support/module_test_kit.dart';

void main() {
  test('watchChanges ignores shared-channel hints, not own ones', () async {
    final kit = ModuleTestKit();
    addTearDown(kit.dispose);
    final repository = HostPlansRepositoryImpl(
      HostPlansRemoteDataSource(kit.api),
      kit.hub,
    );
    await kit.hub.start(userId: 1, role: 'girl', membersChannel: true);
    var changes = 0;
    final subscription = repository.watchChanges().listen((_) => changes++);
    addTearDown(subscription.cancel);
    kit.socket.eventController.add(
      const ReverbEvent(
        channel: 'private-App.Members.girl',
        event: 'member.page.updated',
        data: {
          'resources': ['profile'],
        },
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(changes, 0);
    kit.pushUpdate(['profile']);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(changes, 1);
  });
}
