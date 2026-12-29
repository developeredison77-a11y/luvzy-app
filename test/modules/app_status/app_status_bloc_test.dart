import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/modules/app_status/domain/entities/app_block.dart';
import 'package:luvzy_app/modules/app_status/domain/entities/app_status.dart';
import 'package:luvzy_app/modules/app_status/domain/usecases/get_app_status.dart';
import 'package:luvzy_app/modules/app_status/domain/usecases/get_installed_version.dart';
import 'package:luvzy_app/modules/app_status/domain/usecases/open_store.dart';
import 'package:luvzy_app/modules/app_status/domain/usecases/watch_app_status.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_bloc.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_event.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_state.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';

import '../../fakes/app_status/fake_app_status_repository.dart';
import '../../fakes/auth/fake_auth_repository.dart';

const _store = 'https://play.google.com/store/apps/details?id=in.luvzy.app';

const _maintenance = AppStatus(
  maintenance: MaintenanceStatus(enabled: true, title: 'Down'),
);
const _forced = AppStatus(
  update: UpdateStatus(
    minimumVersion: '2.0.0',
    latestVersion: '2.0.0',
    mode: UpdateMode.mandatory,
    storeUrl: _store,
  ),
);
const _optional = AppStatus(
  update: UpdateStatus(latestVersion: '1.5.0', storeUrl: _store),
);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  late FakeAppStatusRepository repository;
  late FakeAuthRepository auth;
  late AppLifecycle lifecycle;
  late StreamController<bool> callStream;
  late bool inCall;
  late DateTime clock;
  late AppStatusBloc bloc;

  AppStatusBloc build({Duration poll = const Duration(milliseconds: 40)}) =>
      AppStatusBloc(
        getAppStatus: GetAppStatus(repository),
        getInstalledVersion: GetInstalledVersion(repository),
        openStore: OpenStore(repository),
        signOut: SignOut(auth),
        watchRealtime: WatchAppStatusRealtime(repository),
        watchHints: WatchAppStatusHints(repository),
        lifecycle: lifecycle,
        callInProgress: () => inCall,
        callActivity: callStream.stream,
        pollInterval: poll,
        now: () => clock,
      );

  setUp(() {
    repository = FakeAppStatusRepository();
    auth = FakeAuthRepository();
    lifecycle = AppLifecycle();
    callStream = StreamController<bool>.broadcast();
    inCall = false;
    clock = DateTime(2026, 12, 24, 10);
    bloc = build();
  });

  tearDown(() async {
    await bloc.close();
    await callStream.close();
    await repository.dispose();
    lifecycle.dispose();
  });

  Future<void> start() async {
    bloc.add(const AppStatusStarted());
    await _settle();
  }

  void callStarts() {
    inCall = true;
    callStream.add(true);
  }

  void callEnds() {
    inCall = false;
    callStream.add(false);
  }

  group('fetch', () {
    test('fetches once on start; a clear status is Clear', () async {
      await start();
      expect(repository.fetches, 1);
      expect(bloc.state, const AppStatusClear());
    });

    test('maintenance blocks, and unblocks when switched off', () async {
      repository.status = _maintenance;
      await start();
      expect(
        bloc.state,
        const AppStatusBlocked(
          block: AppBlockMaintenance(title: 'Down'),
          deferred: false,
        ),
      );
      repository.status = const AppStatus();
      repository.realtime.add(null);
      await _settle();
      expect(bloc.state, const AppStatusClear());
    });

    test('forced update uses the installed version', () async {
      repository.status = _forced;
      repository.version = '1.9.9';
      await start();
      expect(bloc.state, isA<AppStatusBlocked>());
      await bloc.close();
      bloc = build();
      repository.version = '2.0.0';
      await start();
      expect(bloc.state, const AppStatusClear());
    });

    test('a first-ever failure stays unblocked and says nothing', () async {
      repository.failure = const Failure(FailureKind.network);
      await start();
      expect(bloc.state, const AppStatusInitial());
    });

    test('a later failure keeps the last known status', () async {
      repository.status = _maintenance;
      await start();
      repository.failure = const Failure(FailureKind.timeout);
      repository.hints.add(null);
      await _settle();
      expect(bloc.state, isA<AppStatusBlocked>());
    });

    test('realtime and API hints refetch', () async {
      await start();
      repository.realtime.add(null);
      await _settle();
      expect(repository.fetches, 2);
      repository.hints.add(null);
      await _settle();
      expect(repository.fetches, 3);
    });

    test('a hint during a fetch triggers one more read, not a pile', () async {
      repository.gate = Completer<void>();
      bloc.add(const AppStatusStarted());
      await _settle();
      repository.hints.add(null);
      repository.hints.add(null);
      await _settle();
      expect(repository.fetches, 1);
      repository.status = _maintenance;
      repository.gate!.complete();
      await _settle();
      expect(repository.fetches, 2);
      expect(bloc.state, isA<AppStatusBlocked>());
    });

    test('the first hint from a clear state refreshes at once', () async {
      await start();
      repository.status = _maintenance;
      repository.hints.add(null);
      await _settle();
      expect(repository.fetches, 2);
      expect(bloc.state, isA<AppStatusBlocked>());
    });

    test('hints are ignored while a block screen is shown', () async {
      await bloc.close();
      bloc = build(poll: const Duration(hours: 1));
      repository.status = _maintenance;
      await start();
      expect(repository.fetches, 1);
      repository.hints.add(null);
      repository.hints.add(null);
      await _settle();
      expect(repository.fetches, 1);
      // Realtime and the poll still read the status.
      repository.status = const AppStatus();
      repository.realtime.add(null);
      await _settle();
      expect(bloc.state, const AppStatusClear());
    });

    test('a deferred block still follows hints', () async {
      repository.status = _maintenance;
      callStarts();
      await start();
      expect(
        bloc.state,
        isA<AppStatusBlocked>().having((s) => s.deferred, 'deferred', isTrue),
      );
      repository.status = const AppStatus();
      repository.hints.add(null);
      await _settle();
      expect(bloc.state, const AppStatusClear());
    });
  });

  group('resume', () {
    test('within 30 s no fetch; after 30 s a fetch', () async {
      await start();
      clock = clock.add(const Duration(seconds: 29));
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await _settle();
      expect(repository.fetches, 1);

      clock = clock.add(const Duration(seconds: 2));
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await _settle();
      expect(repository.fetches, 2);
    });

    test('resume after a failed first fetch tries again at once', () async {
      repository.failure = const Failure(FailureKind.network);
      await start();
      repository.failure = null;
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await _settle();
      expect(repository.fetches, 2);
      expect(bloc.state, const AppStatusClear());
    });
  });

  group('call deferral', () {
    test('a block during a call is deferred, applied when it ends', () async {
      inCall = true;
      repository.status = _maintenance;
      await start();
      expect(
        bloc.state,
        const AppStatusBlocked(
          block: AppBlockMaintenance(title: 'Down'),
          deferred: true,
        ),
      );
      callEnds();
      await _settle();
      expect(
        bloc.state,
        const AppStatusBlocked(
          block: AppBlockMaintenance(title: 'Down'),
          deferred: false,
        ),
      );
    });

    test('a call starting after the block marks it deferred', () async {
      repository.status = _forced;
      repository.version = '1.0.0';
      await start();
      expect((bloc.state as AppStatusBlocked).deferred, isFalse);
      callStarts();
      await _settle();
      expect((bloc.state as AppStatusBlocked).deferred, isTrue);
    });

    test('an optional update waits for the call to end', () async {
      repository.version = '1.0.0';
      repository.status = _optional;
      inCall = true;
      await start();
      expect(bloc.state, const AppStatusClear());
      callEnds();
      await _settle();
      expect(bloc.state, isA<AppStatusOptionalUpdate>());
    });
  });

  group('optional update', () {
    setUp(() {
      repository.version = '1.0.0';
      repository.status = _optional;
    });

    test('Later is remembered for that latest version only', () async {
      await start();
      expect(bloc.state, isA<AppStatusOptionalUpdate>());
      bloc.add(const AppStatusLaterTapped());
      await _settle();
      expect(bloc.state, const AppStatusClear());

      repository.realtime.add(null);
      await _settle();
      expect(bloc.state, const AppStatusClear());

      repository.status = const AppStatus(
        update: UpdateStatus(latestVersion: '1.6.0', storeUrl: _store),
      );
      repository.realtime.add(null);
      await _settle();
      expect(bloc.state, isA<AppStatusOptionalUpdate>());
    });

    test('a forced update still blocks after Later', () async {
      await start();
      bloc.add(const AppStatusLaterTapped());
      repository.status = _forced;
      repository.realtime.add(null);
      await _settle();
      expect(bloc.state, isA<AppStatusBlocked>());
    });
  });

  group('poll', () {
    test('runs only while a block is shown in the foreground', () async {
      repository.status = _maintenance;
      await start();
      final afterStart = repository.fetches;
      await Future<void>.delayed(const Duration(milliseconds: 130));
      expect(repository.fetches, greaterThan(afterStart));

      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
      await _settle();
      final inBackground = repository.fetches;
      await Future<void>.delayed(const Duration(milliseconds: 130));
      expect(repository.fetches, inBackground);
    });

    test('stops once unblocked and when no block exists', () async {
      repository.status = _maintenance;
      await start();
      repository.status = const AppStatus();
      await Future<void>.delayed(const Duration(milliseconds: 90));
      expect(bloc.state, const AppStatusClear());
      final unblocked = repository.fetches;
      await Future<void>.delayed(const Duration(milliseconds: 130));
      expect(repository.fetches, unblocked);
    });

    test('does not run for a clear status', () async {
      await start();
      await Future<void>.delayed(const Duration(milliseconds: 130));
      expect(repository.fetches, 1);
    });

    test('does not run while the block is deferred by a call', () async {
      inCall = true;
      repository.status = _maintenance;
      await start();
      await Future<void>.delayed(const Duration(milliseconds: 130));
      expect(repository.fetches, 1);
    });
  });

  group('actions', () {
    test('store request opens the block store link', () async {
      repository.status = _forced;
      repository.version = '1.0.0';
      await start();
      bloc.add(const AppStatusStoreOpenRequested());
      await _settle();
      expect(repository.opened, [_store]);
    });

    test('a store that cannot open raises the failure counter', () async {
      repository.status = _forced;
      repository.version = '1.0.0';
      repository.storeOpens = false;
      await start();
      bloc.add(const AppStatusStoreOpenRequested());
      await _settle();
      expect((bloc.state as AppStatusBlocked).storeFailures, 1);
      bloc.add(const AppStatusStoreOpenRequested());
      await _settle();
      expect((bloc.state as AppStatusBlocked).storeFailures, 2);
    });

    test('no store link: nothing opens', () async {
      repository.status = _maintenance;
      await start();
      bloc.add(const AppStatusStoreOpenRequested());
      await _settle();
      expect(repository.opened, isEmpty);
    });

    test('logout signs out', () async {
      repository.status = _maintenance;
      await start();
      bloc.add(const AppStatusLogoutRequested());
      await _settle();
      expect(auth.signOutCalls, 1);
    });
  });
}
