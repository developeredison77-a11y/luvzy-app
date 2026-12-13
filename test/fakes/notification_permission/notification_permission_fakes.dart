import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/get_current_account.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/get_session_id.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_call_alerts_readiness.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/open_call_alerts_settings.dart';
import 'package:luvzy_app/modules/notification_permission/domain/entities/app_permission.dart';
import 'package:luvzy_app/modules/notification_permission/domain/entities/notification_permission_status.dart';
import 'package:luvzy_app/modules/notification_permission/domain/repositories/app_permissions_repository.dart';
import 'package:luvzy_app/modules/notification_permission/domain/repositories/notification_permission_repository.dart';
import 'package:luvzy_app/modules/notification_permission/domain/usecases/claim_permissions_prompt_session.dart';
import 'package:luvzy_app/modules/notification_permission/domain/usecases/get_missing_permissions.dart';
import 'package:luvzy_app/modules/notification_permission/domain/usecases/get_notification_permission_status.dart';
import 'package:luvzy_app/modules/notification_permission/domain/usecases/open_app_permission_settings.dart';
import 'package:luvzy_app/modules/notification_permission/domain/usecases/open_notification_settings.dart';
import 'package:luvzy_app/modules/notification_permission/domain/usecases/request_app_permission.dart';
import 'package:luvzy_app/modules/notification_permission/domain/usecases/request_notification_permission.dart';
import 'package:luvzy_app/modules/notification_permission/prompt/presentation/bloc/permissions_prompt_bloc.dart';
import 'package:luvzy_app/modules/notification_permission/prompt/presentation/bloc/permissions_prompt_trigger_bloc.dart';
import 'package:luvzy_app/modules/notification_permission/settings_entry/presentation/bloc/notification_settings_bloc.dart';

import '../auth/fake_auth_repository.dart';
import '../calls/call_fakes.dart';

/// A scripted notification permission (the Settings entry): [current] is
/// what the system reports, [onRequest] what the system prompt answers.
class FakeNotificationPermissionRepository
    implements NotificationPermissionRepository {
  FakeNotificationPermissionRepository({
    this.current = NotificationPermissionStatus.notDetermined,
    this.onRequest = NotificationPermissionStatus.granted,
  });

  NotificationPermissionStatus current;
  NotificationPermissionStatus onRequest;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<NotificationPermissionStatus> status() async => current;

  @override
  Future<NotificationPermissionStatus> request() async {
    requests++;
    current = onRequest;
    return current;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

/// The permissions page's phone: [state] is what each permission reads as,
/// [onRequest] what a system prompt answers (default: granted).
class FakeAppPermissionsRepository implements AppPermissionsRepository {
  FakeAppPermissionsRepository({Map<AppPermission, AppPermissionStatus>? state})
    : state = {
        for (final permission in AppPermission.values)
          if (permission != AppPermission.fullScreenCalls)
            permission: AppPermissionStatus.granted,
        ...?state,
      };

  final Map<AppPermission, AppPermissionStatus> state;
  final onRequest = <AppPermission, AppPermissionStatus>{};
  final requested = <AppPermission>[];
  final settingsOpened = <AppPermission>[];
  final claimed = <String>{};

  @override
  Future<Map<AppPermission, AppPermissionStatus>> statuses() async =>
      Map.of(state);

  @override
  Future<AppPermissionStatus> request(AppPermission permission) async {
    requested.add(permission);
    final answer = onRequest[permission] ?? AppPermissionStatus.granted;
    state[permission] = answer;
    return answer;
  }

  @override
  Future<void> openSettings(AppPermission permission) async =>
      settingsOpened.add(permission);

  @override
  Future<bool> claimPromptSession(String sessionId) async =>
      claimed.add(sessionId);
}

/// The permissions page over fakes, with the fakes kept to steer and
/// inspect.
class PermissionsPromptRig {
  PermissionsPromptRig({
    FakeAppPermissionsRepository? permissions,
    String? role = 'boy',
    String? sessionId = 'session-1',
  }) : permissions = permissions ?? FakeAppPermissionsRepository(),
       systemUi = FakeIncomingCallSystemUi(),
       auth = FakeAuthRepository()..currentSessionId = sessionId {
    knowRole(role);
  }

  final FakeAppPermissionsRepository permissions;
  final FakeIncomingCallSystemUi systemUi;
  final FakeAuthRepository auth;

  /// The signed-in account's role (`boy`/`girl`); null: the account cannot be
  /// read yet.
  void knowRole(String? role) => auth.onRefresh = role == null
      ? () async => throw const Failure(FailureKind.network)
      : () async => Account(id: 1, name: 'Test', role: role);

  GetMissingPermissions get _getMissing => GetMissingPermissions(
    permissions,
    GetCurrentAccount(auth),
    GetCallAlertsReadiness(systemUi),
  );

  PermissionsPromptBloc promptBloc() => PermissionsPromptBloc(
    getMissing: _getMissing,
    requestPermission: RequestAppPermission(permissions),
    openSettings: OpenAppPermissionSettings(
      permissions,
      OpenCallAlertsSettings(systemUi),
    ),
  );

  PermissionsPromptTriggerBloc triggerBloc() => PermissionsPromptTriggerBloc(
    getSessionId: GetSessionId(auth),
    claimSession: ClaimPermissionsPromptSession(permissions),
    getMissing: _getMissing,
  );
}

/// The Settings entry over a fake notification repository.
class NotificationSettingsRig {
  NotificationSettingsRig([FakeNotificationPermissionRepository? repository])
    : repository = repository ?? FakeNotificationPermissionRepository();

  final FakeNotificationPermissionRepository repository;

  NotificationSettingsBloc settingsBloc() => NotificationSettingsBloc(
    getStatus: GetNotificationPermissionStatus(repository),
    requestPermission: RequestNotificationPermission(repository),
    openSettings: OpenNotificationSettings(repository),
  );
}
