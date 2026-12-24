import 'dart:async';

import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/app_status/domain/entities/app_status.dart';
import 'package:luvzy_app/modules/app_status/domain/repositories/app_status_repository.dart';

/// In-memory [AppStatusRepository]: the test sets [status] (or [failure])
/// and pushes realtime/hint events.
class FakeAppStatusRepository implements AppStatusRepository {
  AppStatus status = const AppStatus();
  Failure? failure;
  String? version = '1.0.0';
  bool storeOpens = true;
  int fetches = 0;
  final opened = <String>[];

  /// When set, [fetch] waits for it.
  Completer<void>? gate;

  final realtime = StreamController<void>.broadcast();
  final hints = StreamController<void>.broadcast();

  @override
  Future<AppStatus> fetch() async {
    fetches++;
    final wait = gate;
    if (wait != null) await wait.future;
    final error = failure;
    if (error != null) throw error;
    return status;
  }

  @override
  Stream<void> watchRealtimeChanges() => realtime.stream;

  @override
  Stream<void> watchHints() => hints.stream;

  @override
  Future<String?> installedVersion() async => version;

  @override
  Future<bool> openStore(String url) async {
    opened.add(url);
    return storeOpens;
  }

  Future<void> dispose() async {
    await realtime.close();
    await hints.close();
  }
}
