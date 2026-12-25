import 'dart:async';

import 'package:flutter/widgets.dart';

/// Whether the app is in the foreground, for services and blocs that spend
/// battery in the background (the realtime socket, polls, reloads).
///
/// One observer for the whole app. It counts `resumed` and `inactive` as
/// foreground (the notification shade, the app switcher and split screen
/// without focus keep the window alive), the same rule the incoming-call host
/// uses; `hidden`, `paused` and `detached` are background.
class AppLifecycle with WidgetsBindingObserver {
  AppLifecycle({bool foreground = true}) : _foreground = foreground;

  bool _foreground;
  bool _observing = false;
  final _changes = StreamController<bool>.broadcast();
  final _resumes = StreamController<void>.broadcast();

  bool get isForeground => _foreground;

  /// Fires with the new value on every foreground/background change.
  Stream<bool> get changes => _changes.stream;

  /// Fires on every transition into `resumed` (also from `inactive`, which
  /// [changes] ignores because both count as foreground), for checks that
  /// must run whenever the member returns, such as after Picture-in-Picture.
  Stream<void> get resumes => _resumes.stream;

  /// Starts observing the engine's lifecycle (once).
  void start() {
    if (_observing) return;
    _observing = true;
    final current = WidgetsBinding.instance.lifecycleState;
    if (current != null) _set(_isForeground(current));
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _set(_isForeground(state));
    if (state == AppLifecycleState.resumed && !_resumes.isClosed) {
      _resumes.add(null);
    }
  }

  void dispose() {
    if (_observing) {
      _observing = false;
      WidgetsBinding.instance.removeObserver(this);
    }
    unawaited(_changes.close());
    unawaited(_resumes.close());
  }

  static bool _isForeground(AppLifecycleState state) =>
      state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;

  void _set(bool foreground) {
    if (foreground == _foreground) return;
    _foreground = foreground;
    if (!_changes.isClosed) _changes.add(foreground);
  }
}
