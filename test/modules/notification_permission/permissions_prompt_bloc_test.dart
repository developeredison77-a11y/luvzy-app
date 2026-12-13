// The permissions page logic (rows, allow, settings, resume), the once-per-
// sign-in trigger and the Settings entry.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_alerts.dart';
import 'package:luvzy_app/modules/notification_permission/domain/entities/app_permission.dart';
import 'package:luvzy_app/modules/notification_permission/domain/entities/notification_permission_status.dart';
import 'package:luvzy_app/modules/notification_permission/prompt/presentation/bloc/permissions_prompt_event.dart';
import 'package:luvzy_app/modules/notification_permission/prompt/presentation/bloc/permissions_prompt_state.dart';
import 'package:luvzy_app/modules/notification_permission/prompt/presentation/bloc/permissions_prompt_trigger_event.dart';
import 'package:luvzy_app/modules/notification_permission/prompt/presentation/bloc/permissions_prompt_trigger_state.dart';
import 'package:luvzy_app/modules/notification_permission/settings_entry/presentation/bloc/notification_settings_bloc.dart';

import '../../fakes/notification_permission/notification_permission_fakes.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

const _denied = AppPermissionStatus.denied;
const _blocked = AppPermissionStatus.permanentlyDenied;
const _fullScreenOff = CallAlertsReadiness(
  notifications: true,
  fullScreen: false,
);

List<AppPermission> _listed(PermissionsPromptState state) => switch (state) {
  PermissionsPromptReady(:final rows) => [for (final r in rows) r.permission],
  _ => const [],
};

void main() {
  group('PermissionsPromptBloc', () {
    test('lists only the permissions that are off, in page order', () async {
      final rig = PermissionsPromptRig(
        permissions: FakeAppPermissionsRepository(
          state: {
            AppPermission.pictureInPicture: _denied,
            AppPermission.notifications: _denied,
            AppPermission.microphone: _blocked,
          },
        ),
      );
      final bloc = rig.promptBloc();
      addTearDown(bloc.close);

      bloc.add(const PermissionsPromptStarted());
      await _settle();

      expect(_listed(bloc.state), [
        AppPermission.notifications,
        AppPermission.microphone,
        AppPermission.pictureInPicture,
      ]);
      expect(rig.permissions.requested, isEmpty, reason: 'no prompt by itself');
    });

    test('everything on: closes at once', () async {
      final rig = PermissionsPromptRig();
      final bloc = rig.promptBloc();
      addTearDown(bloc.close);

      bloc.add(const PermissionsPromptStarted());
      await _settle();

      expect(bloc.state, const PermissionsPromptDone(allOn: true));
    });

    test('full-screen calls are listed for girls only', () async {
      final girl = PermissionsPromptRig(role: 'girl');
      girl.systemUi.readinessNow = _fullScreenOff;
      final boy = PermissionsPromptRig();
      boy.systemUi.readinessNow = _fullScreenOff;
      final girlBloc = girl.promptBloc();
      final boyBloc = boy.promptBloc();
      addTearDown(girlBloc.close);
      addTearDown(boyBloc.close);

      girlBloc.add(const PermissionsPromptStarted());
      boyBloc.add(const PermissionsPromptStarted());
      await _settle();

      expect(_listed(girlBloc.state), [AppPermission.fullScreenCalls]);
      expect(boyBloc.state, const PermissionsPromptDone(allOn: true));
    });

    test('Allow requests the permission; granted drops the row', () async {
      final rig = PermissionsPromptRig(
        permissions: FakeAppPermissionsRepository(
          state: {
            AppPermission.camera: _denied,
            AppPermission.microphone: _denied,
          },
        ),
      );
      final bloc = rig.promptBloc();
      addTearDown(bloc.close);

      bloc.add(const PermissionsPromptStarted());
      await _settle();
      bloc.add(const PermissionsPromptAllowPressed(AppPermission.camera));
      await _settle();

      expect(rig.permissions.requested, [AppPermission.camera]);
      expect(_listed(bloc.state), [AppPermission.microphone]);
    });

    test('last row granted closes the page', () async {
      final rig = PermissionsPromptRig(
        permissions: FakeAppPermissionsRepository(
          state: {AppPermission.camera: _denied},
        ),
      );
      final bloc = rig.promptBloc();
      addTearDown(bloc.close);

      bloc.add(const PermissionsPromptStarted());
      await _settle();
      bloc.add(const PermissionsPromptAllowPressed(AppPermission.camera));
      await _settle();

      expect(bloc.state, const PermissionsPromptDone(allOn: true));
    });

    test('permanently denied: Allow opens settings, never prompts', () async {
      final rig = PermissionsPromptRig(
        permissions: FakeAppPermissionsRepository(
          state: {AppPermission.microphone: _blocked},
        ),
      );
      final bloc = rig.promptBloc();
      addTearDown(bloc.close);

      bloc.add(const PermissionsPromptStarted());
      await _settle();
      bloc.add(const PermissionsPromptAllowPressed(AppPermission.microphone));
      await _settle();

      expect(rig.permissions.settingsOpened, [AppPermission.microphone]);
      expect(rig.permissions.requested, isEmpty);
    });

    test('refused once: the next press opens the settings', () async {
      final rig = PermissionsPromptRig(
        permissions: FakeAppPermissionsRepository(
          state: {AppPermission.notifications: _denied},
        ),
      );
      rig.permissions.onRequest[AppPermission.notifications] = _denied;
      final bloc = rig.promptBloc();
      addTearDown(bloc.close);

      bloc.add(const PermissionsPromptStarted());
      await _settle();
      bloc.add(
        const PermissionsPromptAllowPressed(AppPermission.notifications),
      );
      await _settle();
      expect(
        bloc.state,
        const PermissionsPromptReady([
          PermissionPromptRow(AppPermission.notifications, opensSettings: true),
        ]),
      );

      bloc.add(
        const PermissionsPromptAllowPressed(AppPermission.notifications),
      );
      await _settle();

      expect(rig.permissions.requested, [AppPermission.notifications]);
      expect(rig.permissions.settingsOpened, [AppPermission.notifications]);
    });

    test(
      'a notifications row with no system prompt opens settings at once',
      () async {
        // The repository reports Android below 13 as blocked.
        final rig = PermissionsPromptRig(
          permissions: FakeAppPermissionsRepository(
            state: {AppPermission.notifications: _blocked},
          ),
        );
        final bloc = rig.promptBloc();
        addTearDown(bloc.close);

        bloc.add(const PermissionsPromptStarted());
        await _settle();
        bloc.add(
          const PermissionsPromptAllowPressed(AppPermission.notifications),
        );
        await _settle();

        expect(rig.permissions.settingsOpened, [AppPermission.notifications]);
        expect(rig.permissions.requested, isEmpty);
      },
    );

    test('Picture-in-picture and full-screen calls open settings', () async {
      final rig = PermissionsPromptRig(
        role: 'girl',
        permissions: FakeAppPermissionsRepository(
          state: {AppPermission.pictureInPicture: _denied},
        ),
      );
      rig.systemUi.readinessNow = _fullScreenOff;
      final bloc = rig.promptBloc();
      addTearDown(bloc.close);

      bloc.add(const PermissionsPromptStarted());
      await _settle();
      bloc.add(
        const PermissionsPromptAllowPressed(AppPermission.pictureInPicture),
      );
      await _settle();
      bloc.add(
        const PermissionsPromptAllowPressed(AppPermission.fullScreenCalls),
      );
      await _settle();

      expect(rig.permissions.settingsOpened, [AppPermission.pictureInPicture]);
      expect(rig.systemUi.openedSettings, [CallAlertsSetting.fullScreen]);
      expect(rig.permissions.requested, isEmpty);
    });

    test('back from the settings: granted rows drop, empty closes', () async {
      final rig = PermissionsPromptRig(
        permissions: FakeAppPermissionsRepository(
          state: {
            AppPermission.pictureInPicture: _denied,
            AppPermission.camera: _blocked,
          },
        ),
      );
      final bloc = rig.promptBloc();
      addTearDown(bloc.close);

      bloc.add(const PermissionsPromptStarted());
      await _settle();
      rig.permissions.state[AppPermission.camera] = AppPermissionStatus.granted;
      bloc.add(const PermissionsPromptResumed());
      await _settle();
      expect(_listed(bloc.state), [AppPermission.pictureInPicture]);

      rig.permissions.state[AppPermission.pictureInPicture] =
          AppPermissionStatus.granted;
      bloc.add(const PermissionsPromptResumed());
      await _settle();
      expect(bloc.state, const PermissionsPromptDone(allOn: true));
    });

    test('Not now closes without asking anything', () async {
      final rig = PermissionsPromptRig(
        permissions: FakeAppPermissionsRepository(
          state: {AppPermission.camera: _denied},
        ),
      );
      final bloc = rig.promptBloc();
      addTearDown(bloc.close);

      bloc.add(const PermissionsPromptStarted());
      await _settle();
      bloc.add(const PermissionsPromptDeclined());
      await _settle();

      expect(bloc.state, const PermissionsPromptDone(allOn: false));
      expect(rig.permissions.requested, isEmpty);
    });
  });

  group('PermissionsPromptTriggerBloc', () {
    PermissionsPromptRig cameraOff({String? sessionId = 'session-1'}) =>
        PermissionsPromptRig(
          sessionId: sessionId,
          permissions: FakeAppPermissionsRepository(
            state: {AppPermission.camera: _denied},
          ),
        );

    test('first Home arrival of a sign-in with something off is due', () async {
      final bloc = cameraOff().triggerBloc();
      addTearDown(bloc.close);

      bloc.add(const PermissionsPromptHomeReached());
      await _settle();

      expect(bloc.state, const PermissionsPromptTriggerDue('session-1'));
    });

    test('nothing off: not due', () async {
      final bloc = PermissionsPromptRig().triggerBloc();
      addTearDown(bloc.close);

      bloc.add(const PermissionsPromptHomeReached());
      await _settle();

      expect(bloc.state, const PermissionsPromptTriggerIdle());
    });

    test('repeated Home arrivals open it once', () async {
      final bloc = cameraOff().triggerBloc();
      addTearDown(bloc.close);
      final states = <PermissionsPromptTriggerState>[];
      final sub = bloc.stream.listen(states.add);
      addTearDown(sub.cancel);

      bloc
        ..add(const PermissionsPromptHomeReached())
        ..add(const PermissionsPromptHomeReached());
      await _settle();
      bloc.add(const PermissionsPromptHomeReached());
      await _settle();

      expect(states, [const PermissionsPromptTriggerDue('session-1')]);
    });

    test('an app restart in the same sign-in is not due again', () async {
      final rig = cameraOff();
      final first = rig.triggerBloc();
      addTearDown(first.close);
      first.add(const PermissionsPromptHomeReached());
      await _settle();
      expect(first.state, const PermissionsPromptTriggerDue('session-1'));

      // New app run: a fresh bloc over the same remembered storage.
      final second = rig.triggerBloc();
      addTearDown(second.close);
      second.add(const PermissionsPromptHomeReached());
      await _settle();

      expect(second.state, const PermissionsPromptTriggerIdle());
    });

    test('a new login after sign-out is a new session: due again', () async {
      final rig = cameraOff();
      final bloc = rig.triggerBloc();
      addTearDown(bloc.close);
      final states = <PermissionsPromptTriggerState>[];
      final sub = bloc.stream.listen(states.add);
      addTearDown(sub.cancel);

      bloc.add(const PermissionsPromptHomeReached());
      await _settle();
      rig.auth.currentSessionId = 'session-2';
      bloc.add(const PermissionsPromptHomeReached());
      await _settle();

      expect(states, [
        const PermissionsPromptTriggerDue('session-1'),
        const PermissionsPromptTriggerDue('session-2'),
      ]);
    });

    test('a session counts even when nothing was off (no late nag)', () async {
      final rig = PermissionsPromptRig();
      final first = rig.triggerBloc();
      addTearDown(first.close);
      first.add(const PermissionsPromptHomeReached());
      await _settle();
      rig.permissions.state[AppPermission.camera] = _denied;

      final restarted = rig.triggerBloc();
      addTearDown(restarted.close);
      restarted.add(const PermissionsPromptHomeReached());
      await _settle();

      expect(restarted.state, const PermissionsPromptTriggerIdle());
    });

    test(
      'no session id (old session, unreadable storage): never due',
      () async {
        final bloc = cameraOff(sessionId: null).triggerBloc();
        addTearDown(bloc.close);

        bloc.add(const PermissionsPromptHomeReached());
        await _settle();

        expect(bloc.state, const PermissionsPromptTriggerIdle());
      },
    );
  });

  group('NotificationSettingsBloc', () {
    test('loads the status and turns notifications on from Settings', () async {
      final rig = NotificationSettingsRig(
        FakeNotificationPermissionRepository(
          current: NotificationPermissionStatus.denied,
        ),
      );
      final bloc = rig.settingsBloc();
      addTearDown(bloc.close);

      bloc.add(const NotificationSettingsStarted());
      await _settle();
      bloc.add(const NotificationSettingsActionPressed());
      await _settle();

      expect(rig.repository.requests, 1);
      expect(
        bloc.state,
        const NotificationSettingsLoaded(NotificationPermissionStatus.granted),
      );
    });

    test('a fresh refusal does not open the phone settings', () async {
      final rig = NotificationSettingsRig(
        FakeNotificationPermissionRepository(
          current: NotificationPermissionStatus.denied,
          onRequest: NotificationPermissionStatus.permanentlyDenied,
        ),
      );
      final bloc = rig.settingsBloc();
      addTearDown(bloc.close);

      bloc.add(const NotificationSettingsStarted());
      await _settle();
      bloc.add(const NotificationSettingsActionPressed());
      await _settle();

      expect(rig.repository.settingsOpened, 0);
    });

    test('blocked: the action opens the phone settings', () async {
      final rig = NotificationSettingsRig(
        FakeNotificationPermissionRepository(
          current: NotificationPermissionStatus.permanentlyDenied,
        ),
      );
      final bloc = rig.settingsBloc();
      addTearDown(bloc.close);

      bloc.add(const NotificationSettingsStarted());
      await _settle();
      bloc.add(const NotificationSettingsActionPressed());
      await _settle();

      expect(rig.repository.settingsOpened, 1);
      expect(rig.repository.requests, 0);
    });
  });
}
