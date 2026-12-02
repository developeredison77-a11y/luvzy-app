import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/host_plans/data/datasources/host_plans_remote_data_source.dart';
import 'package:luvzy_app/modules/host_plans/plans/presentation/format/plan_formats.dart';

import '../../fakes/support/module_test_kit.dart';

void main() {
  test('selection sends server plan id with PUT', () async {
    final kit = ModuleTestKit();
    addTearDown(kit.dispose);
    kit.adapter.reply('PUT', '/host/plans/selection', 200, {'data': {}});
    await HostPlansRemoteDataSource(kit.api).select(12);
    expect(kit.adapter.sent('PUT', '/host/plans/selection').single.json, {
      'plan_id': 12,
    });
  });

  test('support prefill retains plan names and formats amounts for India', () {
    final route = Uri.parse(
      hostPlanContactLocation(
        appText,
        currentPlan: 'Basic',
        requestedPlan: 'Gold',
      ),
    );
    expect(route.queryParameters['topic'], 'host_plan');
    expect(route.queryParameters['message'], contains('Basic'));
    expect(route.queryParameters['message'], contains('Gold'));
    expect(formatPaise('en', 123456), '₹1,234.56');
  });
}
