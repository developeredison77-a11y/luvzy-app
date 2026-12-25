import 'dart:async';

import 'package:luvzy_app/modules/developer_options/domain/repositories/developer_options_repository.dart';

class FakeDeveloperOptionsRepository implements DeveloperOptionsRepository {
  bool enabled = false;
  Object? error;
  int checks = 0;
  int opened = 0;
  int closed = 0;

  /// Platform change events: `changes.add(true)` is the switch flipping on.
  final changes = StreamController<bool>.broadcast();

  @override
  Future<bool> isEnabled() async {
    checks++;
    final failure = error;
    if (failure != null) throw failure;
    return enabled;
  }

  @override
  Stream<bool> watch() => changes.stream;

  @override
  Future<bool> openSettings() async {
    opened++;
    return true;
  }

  @override
  Future<void> closeApp() async {
    closed++;
  }
}
