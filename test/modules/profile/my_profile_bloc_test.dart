// Ports of the presence tests of test/profile_test.dart plus new tests for
// the own-profile bloc (load, failure, realtime, call activity, sign out).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/profile/domain/entities/profile_photo.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/set_presence.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/bloc/my_profile_bloc.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/bloc/my_profile_event.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/bloc/my_profile_state.dart';

import '../../fakes/profile/profile_kit.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late ProfileKit profile;
  late MyProfileBloc bloc;

  setUp(() {
    kit = ModuleTestKit();
    profile = ProfileKit(kit);
    bloc = profile.myProfileBloc();
  });

  tearDown(() async {
    if (!bloc.isClosed) await bloc.close();
    await profile.dispose();
    await kit.dispose();
  });

  Future<MyProfileLoaded> loaded() async {
    bloc.add(const MyProfileStarted());
    return await bloc.stream.firstWhere((s) => s is MyProfileLoaded)
        as MyProfileLoaded;
  }

  test('loads the profile and the photo review state', () async {
    profileRoutes(kit);
    final states = <MyProfileState>[];
    final sub = bloc.stream.listen(states.add);
    final state = await loaded();
    await sub.cancel();
    expect(states.first, isA<MyProfileLoading>());
    expect(state.profile.name, 'Asha Rao');
    expect(state.photoReview, PhotoReview.pending);
    expect(state.online, isTrue);
  });

  test('a failed load shows the failure and Retry loads again', () async {
    kit.adapter
      ..reply('GET', '/auth/me', 500, {'message': 'Boom.'})
      ..reply('GET', '/home', 200, homeJson())
      ..reply('GET', '/home/profile/photo/status', 500, {'message': 'Boom.'});
    bloc.add(const MyProfileStarted());
    final failure =
        await bloc.stream.firstWhere((s) => s is MyProfileFailure)
            as MyProfileFailure;
    expect(failure.failure.serverMessage, 'Boom.');
    profileRoutes(kit);
    bloc.add(const MyProfileRetried());
    await bloc.stream.firstWhere((s) => s is MyProfileLoaded);
  });

  test('a photo status failure does not hide the profile', () async {
    profileRoutes(kit);
    kit.adapter.reply('GET', '/home/profile/photo/status', 500, {
      'message': 'Boom.',
    });
    final state = await loaded();
    expect(state.profile.name, 'Asha Rao');
    expect(state.photoReview, PhotoReview.none);
  });

  test('presence toggles optimistically and reverts when refused', () async {
    profileRoutes(kit);
    kit.adapter.reply('PATCH', '/home/presence', 200, {'online': false});
    await loaded();
    final states = <MyProfileState>[];
    final sub = bloc.stream.listen(states.add);
    final completed = bloc.stream.firstWhere(
      (s) => s is MyProfileLoaded && !s.presenceBusy && !s.online,
    );
    bloc.add(const MyProfilePresenceChanged(false));
    await completed;
    expect((states.first as MyProfileLoaded).online, isFalse);
    expect((states.first as MyProfileLoaded).presenceBusy, isTrue);
    final done = bloc.state as MyProfileLoaded;
    expect(done, isA<MyProfilePresenceSaved>());
    expect(done.online, isFalse);
    expect(done.presenceBusy, isFalse);
    expect(kit.adapter.sent('PATCH', '/home/presence').single.json, {
      'online': false,
    });

    kit.adapter.reply('PATCH', '/home/presence', 403, {
      'message': 'Not allowed.',
    });
    states.clear();
    final refused = bloc.stream.firstWhere((s) => s is MyProfilePresenceFailed);
    bloc.add(const MyProfilePresenceChanged(true));
    await refused;
    await sub.cancel();
    final failed = states.whereType<MyProfilePresenceFailed>().single;
    expect(failed.failure.serverMessage, 'Not allowed.');
    expect(failed.online, isFalse);
    expect((bloc.state as MyProfileLoaded).online, isFalse);
  });

  test('a realtime profile or presence change reloads the profile', () async {
    profileRoutes(kit);
    await loaded();
    expect(kit.adapter.sent('GET', '/auth/me'), hasLength(1));
    kit.adapter.reply('GET', '/home', 200, homeJson(online: false));
    final profileReload = bloc.stream.firstWhere(
      (s) => s is MyProfileLoaded && !s.online,
    );
    kit.pushUpdate(['profile']);
    await profileReload;
    expect(kit.adapter.sent('GET', '/auth/me'), hasLength(2));
    kit.adapter.reply('GET', '/home', 200, homeJson());
    final presenceReload = bloc.stream.firstWhere(
      (s) => s is MyProfileLoaded && s.online,
    );
    kit.pushUpdate(['presence']);
    await presenceReload;
    expect(kit.adapter.sent('GET', '/auth/me'), hasLength(3));
    expect((bloc.state as MyProfileLoaded).online, isTrue);
    final walletDelivered = kit.hub.updates.first;
    kit.pushUpdate(['wallet']);
    await walletDelivered;
    await Future<void>.delayed(Duration.zero);
    expect(kit.adapter.sent('GET', '/auth/me'), hasLength(3));
  });

  test('a failed background reload keeps the profile on screen', () async {
    profileRoutes(kit);
    await loaded();
    final requestReached = Completer<void>();
    final response = Completer<FakeResponse>();
    kit.adapter.on('GET', '/auth/me', (_) {
      requestReached.complete();
      return response.future;
    });
    kit.pushUpdate(['profile']);
    await requestReached.future;
    response.complete(FakeResponse.json(500, {'message': 'Boom.'}));
    await bloc.close();
    expect(bloc.state, isA<MyProfileLoaded>());
  });

  test(
    'an ended incoming ring or resumed listening reloads the profile',
    () async {
      profileRoutes(kit);
      await loaded();
      kit.adapter.reply('GET', '/home', 200, homeJson(online: false));
      final ringReload = bloc.stream.firstWhere(
        (s) => s is MyProfileLoaded && !s.online,
      );
      profile.callActivity.controller.add(const IncomingRingEnded());
      await ringReload;
      expect(kit.adapter.sent('GET', '/home'), hasLength(2));
      kit.adapter.reply('GET', '/home', 200, homeJson());
      final resumedReload = bloc.stream.firstWhere(
        (s) => s is MyProfileLoaded && s.online,
      );
      profile.callActivity.controller.add(const IncomingListeningResumed());
      await resumedReload;
      expect(kit.adapter.sent('GET', '/home'), hasLength(3));
      final activityDelivered = Completer<void>();
      final activitySub = profile.callActivity.controller.stream.listen((
        event,
      ) {
        if (event is CallBalanceReported) activityDelivered.complete();
      });
      profile.callActivity.controller.add(const CallFinished());
      profile.callActivity.controller.add(const CallBalanceReported(10));
      await activityDelivered.future;
      await Future<void>.delayed(Duration.zero);
      await activitySub.cancel();
      expect(kit.adapter.sent('GET', '/home'), hasLength(3));
    },
  );

  test('refresh completes its completer', () async {
    profileRoutes(kit);
    await loaded();
    final done = Completer<void>();
    bloc.add(MyProfileRefreshRequested(done: done));
    await done.future.timeout(const Duration(seconds: 5));
  });

  test('sign out calls the server and marks the page as signing out', () async {
    profileRoutes(kit);
    final requestReached = Completer<void>();
    final response = Completer<FakeResponse>();
    kit.adapter.on('POST', '/auth/logout', (_) {
      if (!requestReached.isCompleted) requestReached.complete();
      return response.future;
    });
    await loaded();
    final signedOut = profile.auth.sessionChanges.firstWhere(
      (event) => event is SessionEnded,
    );
    bloc.add(const MyProfileSignOutRequested());
    await requestReached.future;
    expect(kit.adapter.sent('POST', '/auth/logout'), hasLength(1));
    expect((bloc.state as MyProfileLoaded).signingOut, isTrue);
    bloc.add(const MyProfileSignOutRequested());
    await Future<void>.delayed(Duration.zero);
    response.complete(FakeResponse.json(200, {'message': 'Bye.'}));
    await signedOut;
    expect(kit.adapter.sent('POST', '/auth/logout'), hasLength(1));
  });

  test('presence set elsewhere updates the shown presence', () async {
    profileRoutes(kit);
    await loaded();
    expect((bloc.state as MyProfileLoaded).online, isTrue);
    kit.adapter.reply('PATCH', '/home/presence', 200, {'online': false});
    final shown = bloc.stream.firstWhere(
      (s) => s is MyProfileLoaded && !s.online,
    );
    await SetPresence(profile.repository)(false);
    final state = await shown as MyProfileLoaded;
    expect(state.presenceBusy, isFalse);
    expect(state.profile.name, 'Asha Rao');
  });

  test('presence set elsewhere waits for an in-flight toggle', () async {
    profileRoutes(kit);
    await loaded();
    final release = Completer<void>();
    kit.adapter.on('PATCH', '/home/presence', (request) async {
      await release.future;
      return FakeResponse.json(200, {'online': false});
    });
    bloc.add(const MyProfilePresenceChanged(false));
    await bloc.stream.firstWhere((s) => s is MyProfileLoaded && s.presenceBusy);
    // Another screen reports online while this toggle is still in flight.
    bloc.add(const MyProfilePresenceApplied(true));
    await Future<void>.delayed(Duration.zero);
    final busy = bloc.state as MyProfileLoaded;
    expect(busy.presenceBusy, isTrue);
    expect(busy.online, isFalse);
    release.complete();
    final done =
        await bloc.stream.firstWhere(
              (s) => s is MyProfileLoaded && !s.presenceBusy,
            )
            as MyProfileLoaded;
    expect(done.online, isFalse);
  });

  group('call lock', () {
    late StreamController<bool> changes;
    late bool inCall;

    setUp(() {
      inCall = false;
      changes = StreamController<bool>.broadcast();
      bloc = profile.myProfileBloc(
        callInProgress: () => inCall,
        callInProgressChanges: changes.stream,
      );
    });

    tearDown(() => changes.close());

    test(
      'locks the presence switch while a call runs and unlocks after',
      () async {
        profileRoutes(kit);
        expect((await loaded()).presenceLocked, isFalse);

        inCall = true;
        changes.add(true);
        final locked =
            await bloc.stream.firstWhere(
                  (s) => s is MyProfileLoaded && s.presenceLocked,
                )
                as MyProfileLoaded;
        expect(locked.profile.name, 'Asha Rao');

        inCall = false;
        changes.add(false);
        await bloc.stream.firstWhere(
          (s) => s is MyProfileLoaded && !s.presenceLocked,
        );
      },
    );

    test('opening the page during a call starts locked', () async {
      profileRoutes(kit);
      inCall = true;
      expect((await loaded()).presenceLocked, isTrue);
    });

    test(
      'a presence change while locked is refused without a request',
      () async {
        profileRoutes(kit);
        inCall = true;
        await loaded();
        bloc.add(const MyProfilePresenceChanged(false));
        final failed =
            await bloc.stream.firstWhere((s) => s is MyProfilePresenceFailed)
                as MyProfilePresenceFailed;
        expect(failed.failure.code, SetPresence.lockedInCall);
        expect(failed.online, isTrue);
        expect(kit.adapter.sent('PATCH', '/home/presence'), isEmpty);
      },
    );

    test('sign out during a call is refused and the session stays', () async {
      profileRoutes(kit);
      inCall = true;
      await loaded();
      bloc.add(const MyProfileSignOutRequested());
      final refused =
          await bloc.stream.firstWhere((s) => s is MyProfileSignOutRefused)
              as MyProfileSignOutRefused;
      expect(refused.signingOut, isFalse);
      expect(kit.adapter.sent('POST', '/auth/logout'), isEmpty);
      expect(await kit.tokens.read(), isNotNull);
    });

    test('a repeated sign out refusal is a new state each time', () async {
      profileRoutes(kit);
      inCall = true;
      await loaded();
      final seen = <MyProfileState>[];
      final sub = bloc.stream.listen(seen.add);
      bloc.add(const MyProfileSignOutRequested());
      await pumpEventQueue();
      bloc.add(const MyProfileSignOutRequested());
      await pumpEventQueue();
      unawaited(sub.cancel());
      expect(seen.whereType<MyProfileSignOutRefused>(), hasLength(2));
    });

    test('a server presence_locked_in_call reverts the switch', () async {
      profileRoutes(kit);
      kit.adapter.reply('PATCH', '/home/presence', 409, {
        'message': 'On a call.',
        'code': 'presence_locked_in_call',
        'online': true,
      });
      await loaded();
      bloc.add(const MyProfilePresenceChanged(false));
      final failed =
          await bloc.stream.firstWhere((s) => s is MyProfilePresenceFailed)
              as MyProfilePresenceFailed;
      expect(failed.failure.code, SetPresence.lockedInCall);
      expect(failed.online, isTrue);
    });
  });
}
