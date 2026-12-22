import 'package:luvzy_app/modules/calls/call_alerts/presentation/bloc/call_alerts_bloc.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/claim_call_alerts_auto_prompt.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/dismiss_battery_advice.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_call_alerts_readiness.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_call_member_role.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/has_dismissed_battery_advice.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/has_explained_call_alerts.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/mark_call_alerts_explained.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/open_call_alerts_settings.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/request_call_alerts_permission.dart';
import 'package:luvzy_app/modules/calls/domain/repositories/call_repository.dart';

import 'call_fakes.dart';

/// A [CallAlertsBloc] over fakes, with the fakes kept for the test to steer
/// and inspect.
class CallAlertsRig {
  CallAlertsRig(CallRepository repository)
    : systemUi = FakeIncomingCallSystemUi(),
      preferences = FakeCallAlertsPreferences() {
    permission = FakeCallAlertsPermission(systemUi);
    bloc = CallAlertsBloc(
      getMemberRole: GetCallMemberRole(repository),
      getReadiness: GetCallAlertsReadiness(systemUi),
      requestPermission: RequestCallAlertsPermission(permission),
      openSettings: OpenCallAlertsSettings(systemUi),
      claimAutoPrompt: ClaimCallAlertsAutoPrompt(preferences),
      hasExplained: HasExplainedCallAlerts(preferences),
      markExplained: MarkCallAlertsExplained(preferences),
      hasDismissedBatteryAdvice: HasDismissedBatteryAdvice(preferences),
      dismissBatteryAdvice: DismissBatteryAdvice(preferences),
    );
  }

  final FakeIncomingCallSystemUi systemUi;
  final FakeCallAlertsPreferences preferences;
  late final FakeCallAlertsPermission permission;
  late final CallAlertsBloc bloc;
}
