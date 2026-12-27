import 'dart:async';

import '../composition/session_hooks.dart';
import 'notification_links.dart';
import 'notification_tap_source.dart';

/// Opens a route. A push keeps what is underneath; a go replaces it.
typedef NotificationRouteOpener = void Function(String path);

/// Sends the `opened` engagement for an inbox notification id.
typedef NotificationOpenedReporter = Future<void> Function(int id);

/// Shows a notification that arrived while the app is on screen.
typedef NotificationForegroundPresenter =
    void Function(NotificationTapEvent event);

/// A tap on a system notification opens the linked page in every app state:
/// killed (the launch tap), background (a tap event) and foreground (the
/// notification is shown in-app instead of in the tray).
///
/// The link is checked against [NotificationLinks]; an unknown one opens the
/// inbox. A tap that arrives before the member is signed in waits (up to
/// [maxWait]) so the router does not drop it. The engagement report is best
/// effort and never delays navigation.
class NotificationTaps {
  NotificationTaps({
    required NotificationTapSource source,
    required NotificationRouteOpener go,
    required NotificationRouteOpener push,
    required bool Function() isSignedIn,
    NotificationOpenedReporter? reportOpened,
    NotificationForegroundPresenter? presentForeground,
    bool Function()? isCallActive,
    Future<bool> Function()? requestUnlock,
    this.retryDelay = const Duration(milliseconds: 250),
    this.maxWait = const Duration(seconds: 10),
  }) : _source = source,
       _go = go,
       _push = push,
       _isSignedIn = isSignedIn,
       _reportOpened = reportOpened,
       _presentForeground = presentForeground,
       _isCallActive = isCallActive,
       _requestUnlock = requestUnlock;

  final NotificationTapSource _source;
  final NotificationRouteOpener _go;
  final NotificationRouteOpener _push;
  final bool Function() _isSignedIn;
  final NotificationOpenedReporter? _reportOpened;
  final NotificationForegroundPresenter? _presentForeground;
  final bool Function()? _isCallActive;
  final Future<bool> Function()? _requestUnlock;
  final Duration retryDelay;
  final Duration maxWait;

  StreamSubscription<NotificationTapEvent>? _subscription;
  NotificationTapEvent? _pending;
  bool _started = false;
  bool _waiting = false;
  int _epoch = 0;

  /// Session hook: starts listening (once) and releases a waiting tap.
  Future<void> onSessionStarted(SessionContext session) async {
    if (!_started) {
      _started = true;
      _subscription = _source.events.listen(_onEvent);
      final initial = await _source.initialTap();
      if (initial != null) _onEvent(initial);
    }
    unawaited(_flush());
  }

  /// Session hook: a tap waiting for a sign-in is dropped.
  Future<void> onSessionEnded() async {
    _epoch++;
    _pending = null;
  }

  Future<void> dispose() async {
    _epoch++;
    _pending = null;
    await _subscription?.cancel();
    _subscription = null;
    _started = false;
  }

  /// Opens [event]'s link and reports it; also used when the member taps the
  /// in-app (foreground) presentation.
  void open(NotificationTapEvent event) {
    final destination = NotificationLinks.resolve(event.link);
    final parent = destination.parent;
    if (_isCallActive?.call() ?? false) {
      // A go replaces the stack and would dispose the live call page, which
      // hangs up. Push full-screen pages on top so Back returns to the call.
      // A shell page pushed over a top-level route duplicates the shell
      // page key, so it is skipped: the call screen stays.
      if (!destination.shell) unawaited(_pushOverCall(destination.path));
    } else if (parent != null) {
      _go(parent);
      _push(destination.path);
    } else {
      _go(destination.path);
    }
    final id = event.notificationId;
    final reporter = _reportOpened;
    if (id != null && reporter != null) {
      unawaited(reporter(id).catchError((Object _) {}));
    }
  }

  /// With the lock screen up the page behind the call must not open before
  /// the phone is unlocked: a cancelled unlock opens nothing.
  Future<void> _pushOverCall(String path) async {
    final unlock = _requestUnlock;
    if (unlock != null) {
      var allowed = false;
      try {
        allowed = await unlock();
      } on Object {
        allowed = false;
      }
      if (!allowed) return;
    }
    _push(path);
  }

  void _onEvent(NotificationTapEvent event) {
    if (event.foreground) {
      if (_isSignedIn()) _presentForeground?.call(event);
      return;
    }
    _pending = event;
    unawaited(_flush());
  }

  Future<void> _flush() async {
    if (_waiting) return;
    _waiting = true;
    final epoch = _epoch;
    try {
      var waited = Duration.zero;
      while (_pending != null && epoch == _epoch) {
        if (_isSignedIn()) {
          final event = _pending!;
          _pending = null;
          open(event);
          return;
        }
        if (waited >= maxWait) {
          _pending = null;
          return;
        }
        await Future<void>.delayed(retryDelay);
        waited += retryDelay;
      }
    } finally {
      _waiting = false;
    }
  }
}
