import 'dart:async';

import 'package:luvzy_app/core/api/api_support.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/composition/session_hooks.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/modules/auth/data/datasources/auth_remote_data_source.dart';
import 'package:luvzy_app/modules/auth/data/datasources/session_id_store.dart';
import 'package:luvzy_app/modules/auth/data/repositories/auth_repository_impl.dart';
import 'package:luvzy_app/modules/auth/domain/repositories/auth_repository.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/refresh_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/restore_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/watch_session.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';

import '../core/fake_http_adapter.dart';
import '../core/fake_reverb_client.dart';
import '../core/memory_secure_storage.dart';
import '../core/memory_token_store.dart';

/// Records what the gate asks of [SessionHooks].
class HookLog {
  final started = <SessionContext>[];
  int ended = 0;

  late final hooks = SessionHooks(
    onStarted: [(session) async => started.add(session)],
    onEnded: [() async => ended++],
  );
}

/// The real auth stack (client → data source → repository) over a fake
/// HTTP adapter and a fake socket.
class AuthStack {
  AuthStack({String? token})
    : adapter = FakeHttpAdapter(),
      tokens = MemoryTokenStore(token),
      sessionStorage = MemorySecureStorage(),
      reverb = FakeReverbClient() {
    ApiSupport.configure(const AppEnv(apiBaseUrl: testApiBase));
    client = testClient(adapter, tokens: tokens);
    hub = RealtimeHub(client: reverb, sessionSignals: client.sessionSignals);
    repository = AuthRepositoryImpl(
      remote: AuthRemoteDataSource(client),
      realtime: hub,
      sessionIds: SessionIdStore(sessionStorage),
    );
  }

  final FakeHttpAdapter adapter;
  final MemoryTokenStore tokens;

  /// Where the sign-in id lives; read it with [SessionIdStore].
  final MemorySecureStorage sessionStorage;
  final FakeReverbClient reverb;
  late final DioApiClient client;
  late final RealtimeHub hub;
  late final AuthRepositoryImpl repository;

  Future<void> dispose() async {
    await repository.dispose();
    await hub.dispose();
    client.dispose();
  }
}

/// An [AuthGateBloc] over [repository].
AuthGateBloc gateFor(AuthRepository repository, HookLog log) => AuthGateBloc(
  restoreSession: RestoreSession(repository),
  refreshSession: RefreshSession(repository),
  watchSessionChanges: WatchSessionChanges(repository),
  watchAccountChanges: WatchAccountChanges(repository),
  hooks: log.hooks,
);

/// Lets streams, microtasks and the fake HTTP round trips settle (real
/// time; not for fake_async tests).
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));
