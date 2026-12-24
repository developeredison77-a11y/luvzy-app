import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/composition/session_hooks.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/modules/app_status/domain/entities/app_status.dart';
import 'package:luvzy_app/modules/app_status/domain/usecases/get_app_status.dart';
import 'package:luvzy_app/modules/app_status/domain/usecases/get_installed_version.dart';
import 'package:luvzy_app/modules/app_status/domain/usecases/open_store.dart';
import 'package:luvzy_app/modules/app_status/domain/usecases/watch_app_status.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_bloc.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_event.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_state.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/widgets/session_recovery_listener.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_event.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';

import '../../fakes/app_status/fake_app_status_repository.dart';
import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';

const _maintenance = AppStatus(
  maintenance: MaintenanceStatus(enabled: true, title: 'Down'),
);

void main() {
  late FakeAppStatusRepository status;
  late FakeAuthRepository auth;
  late HookLog hooks;
  late AppLifecycle lifecycle;
  late StreamController<bool> calls;
  late AppStatusBloc statusBloc;
  late AuthGateBloc gate;

  setUp(() {
    status = FakeAppStatusRepository();
    auth = FakeAuthRepository();
    hooks = HookLog();
    lifecycle = AppLifecycle();
    calls = StreamController<bool>.broadcast();
    statusBloc = AppStatusBloc(
      getAppStatus: GetAppStatus(status),
      getInstalledVersion: GetInstalledVersion(status),
      openStore: OpenStore(status),
      signOut: SignOut(auth),
      watchRealtime: WatchAppStatusRealtime(status),
      watchHints: WatchAppStatusHints(status),
      lifecycle: lifecycle,
      callInProgress: () => false,
      callActivity: calls.stream,
      pollInterval: const Duration(hours: 1),
    );
    gate = gateFor(auth, hooks);
  });

  tearDown(() async {
    await statusBloc.close();
    await gate.close();
    await calls.close();
    await status.dispose();
    await auth.dispose();
    lifecycle.dispose();
  });

  // Real time for the fake I/O, then a pump for the listener's microtasks
  // (its subscription lives in the test zone).
  Future<void> real(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
  }

  Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider<AppStatusBloc>.value(value: statusBloc),
        BlocProvider<AuthGateBloc>.value(value: gate),
      ],
      child: const SessionRecoveryListener(child: SizedBox.shrink()),
    ),
  );

  Future<void> coldStartUnderMaintenance(WidgetTester tester) async {
    status.status = _maintenance;
    auth.onRestore = () async => const SessionRestoredOffline();
    await pumpApp(tester);
    gate.add(const AuthGateStarted());
    statusBloc.add(const AppStatusStarted());
    await real(tester);
    expect(statusBloc.state, isA<AppStatusBlocked>());
    expect(gate.state, const AuthGateActive());
    expect(hooks.started, isEmpty);
  }

  testWidgets('maintenance clears: the account loads and the session starts', (
    tester,
  ) async {
    await coldStartUnderMaintenance(tester);
    auth.onRefresh = () async => testBoy;

    status.status = const AppStatus();
    status.realtime.add(null);
    await real(tester);

    expect(statusBloc.state, const AppStatusClear());
    expect(auth.refreshCalls, 1);
    expect(gate.state, const AuthGateActive(account: testBoy));
    expect(hooks.started, [
      const SessionContext(userId: 1, role: 'boy', isActive: true),
    ]);
  });

  testWidgets('still blocked: the session is left alone', (tester) async {
    await coldStartUnderMaintenance(tester);
    status.realtime.add(null);
    await real(tester);
    expect(statusBloc.state, isA<AppStatusBlocked>());
    expect(auth.refreshCalls, 0);
  });

  testWidgets('a session that has its account is not re-read', (tester) async {
    status.status = _maintenance;
    auth.onRestore = () async => const SessionRestored(testBoy);
    await pumpApp(tester);
    gate.add(const AuthGateStarted());
    statusBloc.add(const AppStatusStarted());
    await real(tester);
    expect(hooks.started, hasLength(1));

    status.status = const AppStatus();
    status.realtime.add(null);
    await real(tester);

    expect(statusBloc.state, const AppStatusClear());
    expect(auth.refreshCalls, 0);
    expect(hooks.started, hasLength(1));
  });

  testWidgets('a failed re-read keeps the member in the app', (tester) async {
    await coldStartUnderMaintenance(tester);
    // onRefresh still throws a network failure.
    status.status = const AppStatus();
    status.realtime.add(null);
    await real(tester);
    expect(auth.refreshCalls, 1);
    expect(gate.state, const AuthGateActive());
  });
}
