import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/local_demo_repository.dart';
import '../../domain/entities/demo_state.dart';
import '../../domain/repositories/demo_repository.dart';

final demoRepositoryProvider = Provider<DemoRepository>(
  (ref) => LocalDemoRepository(),
);
final demoControllerProvider = NotifierProvider<DemoController, DemoState>(
  DemoController.new,
);

/// Device-local preferences and the account fields mirrored from the server
/// session (role, name, city). See [DemoState] for what stays local.
class DemoController extends Notifier<DemoState> {
  late DemoRepository _repository;
  Future<void> _restoring = Future<void>.value();

  /// Completes once locally persisted preferences have been loaded, so server
  /// account data can be applied afterwards without being overwritten.
  Future<void> get restored => _restoring;

  @override
  DemoState build() {
    _repository = ref.read(demoRepositoryProvider);
    _restoring = _restore();
    return DemoState.initial();
  }

  Future<void> _restore() async {
    final restored = await _repository.load();
    if (restored != null) state = restored;
  }

  void _save() => unawaited(_repository.save(state));

  void signIn({required DemoRole role, String? contact}) {
    state = state.copyWith(
      signedIn: true,
      role: role,
      contact: contact ?? state.contact,
    );
    _save();
  }

  void register({
    required String name,
    required String contact,
    required String city,
    required DemoRole role,
  }) {
    state = state.copyWith(
      signedIn: true,
      name: name.trim(),
      contact: contact,
      city: city.trim(),
      role: role,
    );
    _save();
  }

  /// Applies the server's account data (profile type, name, city) locally.
  void syncAccount({required DemoRole role, String? name, String? city}) {
    state = state.copyWith(
      signedIn: true,
      role: role,
      name: name != null && name.trim().isNotEmpty ? name.trim() : null,
      city: city != null && city.trim().isNotEmpty ? city.trim() : null,
    );
    _save();
  }

  void signOut() {
    state = state.copyWith(signedIn: false);
    _save();
  }

  Future<void> clearLocalData() async {
    await _repository.clear();
    state = DemoState.initial();
  }

  void toggleSetting(String key) {
    final settings = Map<String, bool>.from(state.settings)
      ..[key] = !(state.settings[key] ?? false);
    state = state.copyWith(settings: settings);
    _save();
  }

  void setSetting(String key, bool value) {
    final settings = Map<String, bool>.from(state.settings)..[key] = value;
    state = state.copyWith(settings: settings);
    _save();
  }
}
