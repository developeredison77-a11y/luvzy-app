// The settings bloc: load, optimistic notifications and presence switches
// (server value applied, revert on failure), realtime and presence sync, and
// sign out. Replaces the notification preference scenario of the old
// test/demo_state_test.dart ('local discoverability and notification
// preferences persist'); the local discoverable and quiet switches are gone.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/auth/domain/entities/communication_settings.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/profile/domain/entities/stale_communication_settings.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/set_presence.dart';
import 'package:luvzy_app/modules/settings/settings/presentation/bloc/settings_bloc.dart';
import 'package:luvzy_app/modules/settings/settings/presentation/bloc/settings_event.dart';
import 'package:luvzy_app/modules/settings/settings/presentation/bloc/settings_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/profile/profile_kit.dart' show homeJson;
import '../../fakes/settings/settings_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late SettingsKit settings;
  late SettingsBloc bloc;

  setUp(() {
    kit = ModuleTestKit();
    settings = SettingsKit(kit);
    bloc = settings.bloc();
  });

  tearDown(() async {
    if (!bloc.isClosed) await bloc.close();
    await settings.dispose();
    await kit.dispose();
  });

  Future<SettingsLoaded> loaded() async {
    bloc.add(const SettingsStarted());
    return await bloc.stream.firstWhere((s) => s is SettingsLoaded)
        as SettingsLoaded;
  }

  test('loads the account values from the server', () async {
    settingsRoutes(kit, notifications: false, online: false);
    final states = <SettingsState>[];
    final sub = bloc.stream.listen(states.add);
    final state = await loaded();
    await sub.cancel();
    expect(states.first, isA<SettingsLoading>());
    expect(state.isGirl, isTrue);
    expect(state.notificationsEnabled, isFalse);
    expect(state.online, isFalse);
    expect(kit.adapter.sent('GET', '/auth/me'), hasLength(1));
  });

  test('a boy reads no presence', () async {
    settingsRoutes(kit, role: 'boy');
    final state = await loaded();
    expect(state.isGirl, isFalse);
    expect(kit.adapter.sent('GET', '/home'), isEmpty);
    bloc.add(const SettingsPresenceToggled(false));
    await Future<void>.delayed(Duration.zero);
    expect(kit.adapter.sent('PATCH', '/home/presence'), isEmpty);
  });

  test('a failed load shows the failure and Retry loads again', () async {
    kit.adapter.reply('GET', '/auth/me', 500, {'message': 'Boom.'});
    bloc.add(const SettingsStarted());
    final failure =
        await bloc.stream.firstWhere((s) => s is SettingsFailure)
            as SettingsFailure;
    expect(failure.failure.serverMessage, 'Boom.');
    settingsRoutes(kit);
    bloc.add(const SettingsRetried());
    await bloc.stream.firstWhere((s) => s is SettingsLoaded);
  });

  test('notifications switch at once and keep the server value', () async {
    settingsRoutes(kit);
    await loaded();
    kit.adapter.reply('PATCH', '/notification-preferences', 200, {
      'notifications_enabled': false,
    });
    final states = <SettingsState>[];
    final sub = bloc.stream.listen(states.add);
    final saved = bloc.stream.firstWhere((s) => s is SettingsSaved);
    bloc.add(const SettingsNotificationsToggled(false));
    await saved;
    await sub.cancel();
    final first = states.first as SettingsLoaded;
    expect(first.notificationsEnabled, isFalse);
    expect(first.notificationsBusy, isTrue);
    final done = bloc.state as SettingsSaved;
    expect(done.item, SettingsItem.notifications);
    expect(done.notificationsEnabled, isFalse);
    expect(done.notificationsBusy, isFalse);
    expect(kit.adapter.sent('PATCH', '/notification-preferences').single.json, {
      'notifications_enabled': false,
    });
  });

  test('the value the server returns wins over the chosen one', () async {
    settingsRoutes(kit);
    await loaded();
    kit.adapter.reply('PATCH', '/notification-preferences', 200, {
      'notifications_enabled': true,
    });
    final saved = bloc.stream.firstWhere((s) => s is SettingsSaved);
    bloc.add(const SettingsNotificationsToggled(false));
    await saved;
    expect((bloc.state as SettingsLoaded).notificationsEnabled, isTrue);
  });

  test('a refused notifications change goes back with the failure', () async {
    settingsRoutes(kit);
    await loaded();
    kit.adapter.reply('PATCH', '/notification-preferences', 500, {
      'message': 'Boom.',
    });
    final failed = bloc.stream.firstWhere((s) => s is SettingsActionFailed);
    bloc.add(const SettingsNotificationsToggled(false));
    final state = await failed as SettingsActionFailed;
    expect(state.action, SettingsItem.notifications);
    expect(state.failure.serverMessage, 'Boom.');
    expect(state.notificationsEnabled, isTrue);
    expect(state.notificationsBusy, isFalse);
  });

  test('a second tap while saving is ignored', () async {
    settingsRoutes(kit);
    await loaded();
    final release = Completer<void>();
    kit.adapter.on('PATCH', '/notification-preferences', (_) async {
      await release.future;
      return FakeResponse.json(200, {'notifications_enabled': false});
    });
    bloc.add(const SettingsNotificationsToggled(false));
    bloc.add(const SettingsNotificationsToggled(true));
    await bloc.stream.firstWhere(
      (s) => s is SettingsLoaded && s.notificationsBusy,
    );
    release.complete();
    await bloc.stream.firstWhere((s) => s is SettingsSaved);
    expect(
      kit.adapter.sent('PATCH', '/notification-preferences'),
      hasLength(1),
    );
  });

  test('presence switches at once, applies the server value', () async {
    settingsRoutes(kit);
    await loaded();
    kit.adapter.reply('PATCH', '/home/presence', 200, {'online': false});
    final states = <SettingsState>[];
    final sub = bloc.stream.listen(states.add);
    final saved = bloc.stream.firstWhere(
      (s) => s is SettingsSaved && s.item == SettingsItem.presence,
    );
    bloc.add(const SettingsPresenceToggled(false));
    await saved;
    await sub.cancel();
    expect((states.first as SettingsLoaded).online, isFalse);
    expect((states.first as SettingsLoaded).presenceBusy, isTrue);
    expect((bloc.state as SettingsLoaded).online, isFalse);
    expect(kit.adapter.sent('PATCH', '/home/presence').single.json, {
      'online': false,
    });
  });

  test('a refused presence change goes back with the failure', () async {
    settingsRoutes(kit);
    await loaded();
    kit.adapter.reply('PATCH', '/home/presence', 403, {
      'message': 'Not allowed.',
    });
    final failed = bloc.stream.firstWhere((s) => s is SettingsActionFailed);
    bloc.add(const SettingsPresenceToggled(false));
    final state = await failed as SettingsActionFailed;
    expect(state.action, SettingsItem.presence);
    expect(state.failure.serverMessage, 'Not allowed.');
    expect(state.online, isTrue);
    expect(state.presenceBusy, isFalse);
  });

  test('a presence set elsewhere in the app shows here', () async {
    settingsRoutes(kit);
    await loaded();
    // The profile repository reports what the server applied after each
    // SetPresence call; another screen's call comes through the same stream.
    kit.adapter.reply('PATCH', '/home/presence', 200, {'online': false});
    final synced = bloc.stream.firstWhere(
      (s) => s is SettingsLoaded && !s.online,
    );
    await settings.profile.repository.setPresence(false);
    await synced;
    expect((bloc.state as SettingsLoaded).online, isFalse);
  });

  group('communication', () {
    Map<String, Object?> saved({bool v = true, bool a = true, bool c = true}) =>
        {
          'communication': {
            'video_call_enabled': v,
            'audio_call_enabled': a,
            'chat_enabled': c,
          },
          'message': 'Saved.',
        };

    test('a girl loads her settings; a boy has none to change', () async {
      settingsRoutes(kit, audio: false);
      final state = await loaded();
      expect(
        state.communication,
        const CommunicationSettings(audioCall: false),
      );
      await bloc.close();
      bloc = settings.bloc();
      settingsRoutes(kit, role: 'boy');
      await loaded();
      bloc.add(
        const SettingsCommunicationToggled(CommunicationKind.chat, false),
      );
      await Future<void>.delayed(Duration.zero);
      expect(kit.adapter.sent('PATCH', '/home/communication'), isEmpty);
    });

    test('a switch changes at once and keeps the server value', () async {
      settingsRoutes(kit);
      await loaded();
      kit.adapter.reply('PATCH', '/home/communication', 200, saved(v: false));
      final states = <SettingsState>[];
      final sub = bloc.stream.listen(states.add);
      final done = bloc.stream.firstWhere(
        (s) => s is SettingsSaved && s.item == SettingsItem.communication,
      );
      bloc.add(
        const SettingsCommunicationToggled(CommunicationKind.videoCall, false),
      );
      await done;
      await sub.cancel();
      final first = states.first as SettingsLoaded;
      expect(first.communication.videoCall, isFalse);
      expect(first.communicationBusy, isTrue);
      final end = bloc.state as SettingsLoaded;
      expect(end.communication, const CommunicationSettings(videoCall: false));
      expect(end.communicationBusy, isFalse);
      expect(kit.adapter.sent('PATCH', '/home/communication').single.json, {
        'video_call_enabled': false,
        'audio_call_enabled': true,
        'chat_enabled': true,
        'expected': {
          'video_call_enabled': true,
          'audio_call_enabled': true,
          'chat_enabled': true,
        },
      });
    });

    test('a refused change goes back with the failure', () async {
      settingsRoutes(kit);
      await loaded();
      kit.adapter.reply('PATCH', '/home/communication', 422, {
        'message': 'Keep one on.',
        'errors': {
          'communication': ['Keep one on.'],
        },
      });
      final failed = bloc.stream.firstWhere((s) => s is SettingsActionFailed);
      bloc.add(
        const SettingsCommunicationToggled(CommunicationKind.chat, false),
      );
      final state = await failed as SettingsActionFailed;
      expect(state.action, SettingsItem.communication);
      expect(state.failure.fieldError('communication'), 'Keep one on.');
      expect(state.communication, const CommunicationSettings());
      expect(state.communicationBusy, isFalse);
    });

    const expectedAll = {
      'video_call_enabled': true,
      'audio_call_enabled': true,
      'chat_enabled': true,
    };

    test('the save sends the loaded values as expected', () async {
      settingsRoutes(kit, audio: false);
      await loaded();
      kit.adapter.reply(
        'PATCH',
        '/home/communication',
        200,
        saved(v: false, a: false),
      );
      final done = bloc.stream.firstWhere((s) => s is SettingsSaved);
      bloc.add(
        const SettingsCommunicationToggled(CommunicationKind.videoCall, false),
      );
      await done;
      final sent = kit.adapter.sent('PATCH', '/home/communication').single;
      expect(sent.json['expected'], {
        ...expectedAll,
        'audio_call_enabled': false,
      });
    });

    test('a saved value becomes the next expected baseline', () async {
      settingsRoutes(kit);
      await loaded();
      kit.adapter.reply('PATCH', '/home/communication', 200, saved(v: false));
      var done = bloc.stream.firstWhere((s) => s is SettingsSaved);
      bloc.add(
        const SettingsCommunicationToggled(CommunicationKind.videoCall, false),
      );
      await done;
      kit.adapter.reply(
        'PATCH',
        '/home/communication',
        200,
        saved(v: false, a: false),
      );
      done = bloc.stream.firstWhere(
        (s) => s is SettingsSaved && !s.communication.audioCall,
      );
      bloc.add(
        const SettingsCommunicationToggled(CommunicationKind.audioCall, false),
      );
      await done;
      final sent = kit.adapter.sent('PATCH', '/home/communication');
      expect(sent.last.json['expected'], {
        ...expectedAll,
        'video_call_enabled': false,
      });
    });

    test('a stale save fails with the current settings, no retry', () async {
      settingsRoutes(kit);
      await loaded();
      kit.adapter.reply('PATCH', '/home/communication', 409, {
        'message': 'Changed elsewhere.',
        'code': 'stale_settings',
        'changed': false,
        'toast': {'type': 'warning', 'message': 'x'},
        'communication': {...expectedAll, 'audio_call_enabled': false},
      });
      final failed = bloc.stream.firstWhere((s) => s is SettingsActionFailed);
      bloc.add(
        const SettingsCommunicationToggled(CommunicationKind.chat, false),
      );
      final state = await failed as SettingsActionFailed;
      expect(state.action, SettingsItem.communication);
      expect(state.failure, isA<StaleCommunicationSettings>());
      expect(state.failure.serverMessage, 'Changed elsewhere.');
      expect(
        state.communication,
        const CommunicationSettings(audioCall: false),
      );
      expect(state.communicationBusy, isFalse);
      expect(kit.adapter.sent('PATCH', '/home/communication'), hasLength(1));

      // The refreshed values are the new baseline.
      kit.adapter.reply(
        'PATCH',
        '/home/communication',
        200,
        saved(a: false, c: false),
      );
      final done = bloc.stream.firstWhere((s) => s is SettingsSaved);
      bloc.add(
        const SettingsCommunicationToggled(CommunicationKind.chat, false),
      );
      await done;
      final sent = kit.adapter.sent('PATCH', '/home/communication');
      expect(sent.last.json['expected'], {
        ...expectedAll,
        'audio_call_enabled': false,
      });
    });

    test('a realtime account refresh moves the baseline', () async {
      settingsRoutes(kit);
      await loaded();
      kit.adapter.reply(
        'GET',
        '/auth/me',
        200,
        settingsAccountJson(video: false),
      );
      final reloaded = bloc.stream.firstWhere(
        (s) => s is SettingsLoaded && !s.communication.videoCall,
      );
      bloc.add(const SettingsRefreshRequested());
      await reloaded;
      kit.adapter.reply(
        'PATCH',
        '/home/communication',
        200,
        saved(v: false, c: false),
      );
      final done = bloc.stream.firstWhere((s) => s is SettingsSaved);
      bloc.add(
        const SettingsCommunicationToggled(CommunicationKind.chat, false),
      );
      await done;
      final sent = kit.adapter.sent('PATCH', '/home/communication').single;
      expect(sent.json['expected'], {
        ...expectedAll,
        'video_call_enabled': false,
      });
    });

    test('turning the last way off is refused without a request', () async {
      settingsRoutes(kit, video: false, audio: false);
      await loaded();
      bloc.add(
        const SettingsCommunicationToggled(CommunicationKind.chat, false),
      );
      await Future<void>.delayed(Duration.zero);
      expect(kit.adapter.sent('PATCH', '/home/communication'), isEmpty);
      expect(
        (bloc.state as SettingsLoaded).communication,
        const CommunicationSettings(videoCall: false, audioCall: false),
      );
    });
  });

  test('a realtime account or profile change reloads quietly', () async {
    settingsRoutes(kit);
    await loaded();
    kit.adapter.reply(
      'GET',
      '/auth/me',
      200,
      settingsAccountJson(notifications: false),
    );
    final reloaded = bloc.stream.firstWhere(
      (s) => s is SettingsLoaded && !s.notificationsEnabled,
    );
    kit.pushUpdate(['account']);
    await reloaded;
    kit.adapter.reply('GET', '/home', 200, homeJson(online: false));
    final presence = bloc.stream.firstWhere(
      (s) => s is SettingsLoaded && !s.online,
    );
    kit.pushUpdate(['profile']);
    await presence;
  });

  test('a failed quiet reload keeps the page', () async {
    settingsRoutes(kit);
    await loaded();
    final states = <SettingsState>[];
    final sub = bloc.stream.listen(states.add);
    kit.adapter.reply('GET', '/auth/me', 500, {'message': 'Boom.'});
    final done = Completer<void>();
    bloc.add(SettingsRefreshRequested(done: done));
    await done.future;
    await sub.cancel();
    expect(states.whereType<SettingsFailure>(), isEmpty);
    expect(bloc.state, isA<SettingsLoaded>());
  });

  test('sign out tells the server and ends the session', () async {
    settingsRoutes(kit);
    kit.adapter.reply('POST', '/auth/logout', 200, {});
    await loaded();
    final ended = settings.profile.auth.sessionChanges.firstWhere(
      (c) => c is SessionEnded,
    );
    bloc.add(const SettingsSignOutRequested());
    await ended;
    expect((bloc.state as SettingsLoaded).signingOut, isTrue);
    expect(kit.adapter.sent('POST', '/auth/logout'), hasLength(1));
    expect(await kit.tokens.read(), isNull);
  });

  test('a failed sign out request still signs out on the device', () async {
    settingsRoutes(kit);
    kit.adapter.reply('POST', '/auth/logout', 500, {'message': 'Boom.'});
    await loaded();
    final ended = settings.profile.auth.sessionChanges.firstWhere(
      (c) => c is SessionEnded,
    );
    bloc.add(const SettingsSignOutRequested());
    await ended;
    expect(await kit.tokens.read(), isNull);
  });

  test('loads the promotional switch from the preferences', () async {
    settingsRoutes(kit, promotional: false);
    final state = await loaded();
    expect(state.promotionalEnabled, isFalse);
    expect(state.notificationsEnabled, isTrue);
  });

  test('an unreadable preferences answer leaves the page open, on', () async {
    settingsRoutes(kit);
    kit.adapter.reply('GET', '/notification-preferences', 500, {
      'message': 'Boom.',
    });
    final state = await loaded();
    expect(state.promotionalEnabled, isTrue);
  });

  test('the promotional switch sends only its own field', () async {
    settingsRoutes(kit);
    await loaded();
    kit.adapter.reply('PATCH', '/notification-preferences', 200, {
      'notifications_enabled': true,
      'promotional_notifications_enabled': false,
    });
    final states = <SettingsState>[];
    final sub = bloc.stream.listen(states.add);
    final saved = bloc.stream.firstWhere((s) => s is SettingsSaved);
    bloc.add(const SettingsPromotionalToggled(false));
    await saved;
    await sub.cancel();
    final first = states.first as SettingsLoaded;
    expect(first.promotionalEnabled, isFalse);
    expect(first.promotionalBusy, isTrue);
    expect(first.notificationsEnabled, isTrue);
    final done = bloc.state as SettingsSaved;
    expect(done.item, SettingsItem.promotional);
    expect(done.promotionalEnabled, isFalse);
    expect(done.promotionalBusy, isFalse);
    expect(done.notificationsEnabled, isTrue);
    expect(kit.adapter.sent('PATCH', '/notification-preferences').single.json, {
      'promotional_notifications_enabled': false,
    });
  });

  test('a refused promotional change goes back with the failure', () async {
    settingsRoutes(kit);
    await loaded();
    kit.adapter.reply('PATCH', '/notification-preferences', 500, {
      'message': 'Boom.',
    });
    final failed = bloc.stream.firstWhere((s) => s is SettingsActionFailed);
    bloc.add(const SettingsPromotionalToggled(false));
    final state = await failed as SettingsActionFailed;
    expect(state.action, SettingsItem.promotional);
    expect(state.failure.serverMessage, 'Boom.');
    expect(state.promotionalEnabled, isTrue);
    expect(state.promotionalBusy, isFalse);
    expect(state.notificationsEnabled, isTrue);
  });

  group('offline alerts', () {
    test('a host reads the switch from the preferences', () async {
      settingsRoutes(kit, offlineAlerts: false);
      final state = await loaded();
      expect(state.offlineAlertsEnabled, isFalse);
    });

    test('the row stays hidden when the server does not send it', () async {
      settingsRoutes(kit);
      final state = await loaded();
      expect(state.offlineAlertsEnabled, isNull);
      bloc.add(const SettingsOfflineAlertsToggled(false));
      await Future<void>.delayed(Duration.zero);
      expect(kit.adapter.sent('PATCH', '/notification-preferences'), isEmpty);
    });

    test('a boy never has the switch', () async {
      settingsRoutes(kit, role: 'boy', offlineAlerts: true);
      final state = await loaded();
      expect(state.offlineAlertsEnabled, isNull);
    });

    test('switches at once and sends only its own field', () async {
      settingsRoutes(kit, offlineAlerts: true);
      await loaded();
      kit.adapter.reply('PATCH', '/notification-preferences', 200, {
        'offline_alerts_enabled': false,
      });
      final states = <SettingsState>[];
      final sub = bloc.stream.listen(states.add);
      final saved = bloc.stream.firstWhere((s) => s is SettingsSaved);
      bloc.add(const SettingsOfflineAlertsToggled(false));
      await saved;
      await sub.cancel();
      final first = states.first as SettingsLoaded;
      expect(first.offlineAlertsEnabled, isFalse);
      expect(first.offlineAlertsBusy, isTrue);
      final done = bloc.state as SettingsSaved;
      expect(done.item, SettingsItem.offlineAlerts);
      expect(done.offlineAlertsEnabled, isFalse);
      expect(done.offlineAlertsBusy, isFalse);
      expect(
        kit.adapter.sent('PATCH', '/notification-preferences').single.json,
        {'offline_alerts_enabled': false},
      );
    });

    test('a refused change goes back with the failure', () async {
      settingsRoutes(kit, offlineAlerts: true);
      await loaded();
      kit.adapter.reply('PATCH', '/notification-preferences', 500, {
        'message': 'Boom.',
      });
      final failed = bloc.stream.firstWhere((s) => s is SettingsActionFailed);
      bloc.add(const SettingsOfflineAlertsToggled(false));
      final state = await failed as SettingsActionFailed;
      expect(state.action, SettingsItem.offlineAlerts);
      expect(state.failure.serverMessage, 'Boom.');
      expect(state.offlineAlertsEnabled, isTrue);
      expect(state.offlineAlertsBusy, isFalse);
    });

    test(
      'other switches keep the value and a refresh picks up changes',
      () async {
        settingsRoutes(kit, offlineAlerts: true);
        await loaded();
        kit.adapter.reply('PATCH', '/notification-preferences', 200, {
          'notifications_enabled': false,
        });
        final saved = bloc.stream.firstWhere((s) => s is SettingsSaved);
        bloc.add(const SettingsNotificationsToggled(false));
        await saved;
        expect((bloc.state as SettingsLoaded).offlineAlertsEnabled, isTrue);

        // Changed from another device: the quiet reload shows it.
        settingsRoutes(kit, offlineAlerts: false);
        final refreshed = bloc.stream.firstWhere(
          (s) => s is SettingsLoaded && s.offlineAlertsEnabled == false,
        );
        bloc.add(const SettingsRefreshRequested());
        await refreshed;
      },
    );
  });

  group('call lock', () {
    late StreamController<bool> changes;
    late bool inCall;

    setUp(() {
      inCall = false;
      changes = StreamController<bool>.broadcast();
      bloc = settings.bloc(
        callInProgress: () => inCall,
        callInProgressChanges: changes.stream,
      );
    });

    tearDown(() => changes.close());

    test('locks and unlocks the presence switch with the call', () async {
      settingsRoutes(kit);
      expect((await loaded()).presenceLocked, isFalse);

      inCall = true;
      changes.add(true);
      await bloc.stream.firstWhere(
        (s) => s is SettingsLoaded && s.presenceLocked,
      );

      inCall = false;
      changes.add(false);
      await bloc.stream.firstWhere(
        (s) => s is SettingsLoaded && !s.presenceLocked,
      );
    });

    test(
      'a presence toggle while locked is refused without a request',
      () async {
        settingsRoutes(kit);
        inCall = true;
        expect((await loaded()).presenceLocked, isTrue);
        bloc.add(const SettingsPresenceToggled(false));
        final failed =
            await bloc.stream.firstWhere((s) => s is SettingsActionFailed)
                as SettingsActionFailed;
        expect(failed.action, SettingsItem.presence);
        expect(failed.failure.code, SetPresence.lockedInCall);
        expect(failed.online, isTrue);
        expect(kit.adapter.sent('PATCH', '/home/presence'), isEmpty);
      },
    );

    test('sign out during a call is refused and the session stays', () async {
      settingsRoutes(kit);
      inCall = true;
      await loaded();
      bloc.add(const SettingsSignOutRequested());
      final failed =
          await bloc.stream.firstWhere((s) => s is SettingsActionFailed)
              as SettingsActionFailed;
      expect(failed.action, SettingsItem.signOut);
      expect(failed.signingOut, isFalse);
      expect(kit.adapter.sent('POST', '/auth/logout'), isEmpty);
      expect(await kit.tokens.read(), isNotNull);
    });
  });
}
