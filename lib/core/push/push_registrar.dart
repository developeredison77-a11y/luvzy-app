import 'dart:async';

import 'package:flutter/widgets.dart';

import '../composition/session_hooks.dart';
import 'push_device_remote_data_source.dart';
import 'push_messaging.dart';

/// The OS notification permission as the server stores it: `granted`,
/// `denied` or `unknown`. Never throws; null means "do not send it".
typedef NotificationsPermissionReader = Future<String?> Function();

/// The call-alert state as the server stores it. [channel] is `enabled`,
/// `blocked` or `unknown`; [fullScreen] is `granted`, `denied` or `unknown`.
/// Null fields are left out of the post.
typedef CallAlertsState = ({String? channel, String? fullScreen});

/// Never throws; null means "do not send them".
typedef CallAlertsStateReader = Future<CallAlertsState?> Function();

/// Tells the server where to push.
///
/// Every active member registers (boys and girls): incoming calls still go
/// to girls only, the other notifications go to everyone. [start] (session
/// hook) registers with the native side and posts the id together with the
/// notification permission; a later registration event with a new id posts
/// again, and so does a changed permission (checked when the app comes back
/// to the foreground, which is also when the system prompt or the settings
/// page closes). [stop] removes the native registration (the server drops
/// the device row with the session's token). A platform without a push side
/// makes it all a no-op.
class PushRegistrar with WidgetsBindingObserver {
  PushRegistrar({
    required PushMessaging messaging,
    required PushDeviceRemoteDataSource devices,
    NotificationsPermissionReader? notificationsPermission,
    CallAlertsStateReader? callAlertsState,
    DateTime Function()? now,
  }) : _messaging = messaging,
       _devices = devices,
       _permission = notificationsPermission,
       _callAlerts = callAlertsState,
       _now = now ?? DateTime.now;

  final PushMessaging _messaging;
  final PushDeviceRemoteDataSource _devices;
  final NotificationsPermissionReader? _permission;
  final CallAlertsStateReader? _callAlerts;
  final DateTime Function() _now;

  /// A post older than this is repeated so `last_seen_at` stays fresh.
  static const repostAfter = Duration(hours: 12);

  StreamSubscription<String>? _subscription;
  PushRegistration? _registration;
  String? _posted;
  DateTime? _postedAt;
  bool _registered = false;
  bool _observing = false;
  int _generation = 0;
  Future<void>? _stopping;

  Future<void> start(SessionContext session) async {
    if (!session.isActive) return;
    final generation = ++_generation;
    // A logout just before must finish unregistering first.
    try {
      await _stopping;
    } on Object {
      // A failed stop must not block the next registration.
    }
    if (generation != _generation) return;
    await _subscription?.cancel();
    _subscription = null;
    // A new or changed session: the server may not know this id yet.
    _posted = null;
    _postedAt = null;
    final registration = await _messaging.register();
    if (registration == null || generation != _generation) return;
    _registered = true;
    _registration = registration;
    _observe();
    _subscription = _messaging.registrations.listen((id) {
      if (generation != _generation) return;
      final next = PushRegistration(
        id: id,
        appVersion: registration.appVersion,
      );
      _registration = next;
      unawaited(_post(next));
    });
    await _post(registration);
  }

  /// [start] without waiting for it: the native registration and the POST
  /// must never delay the other session hooks. Errors are swallowed.
  Future<void> startInBackground(SessionContext session) {
    unawaited(start(session).catchError((Object _) {}));
    return Future<void>.value();
  }

  /// [stop] without waiting for it, as [startInBackground].
  Future<void> stopInBackground() {
    unawaited(stop().catchError((Object _) {}));
    return Future<void>.value();
  }

  Future<void> stop() => _stopping = _stop();

  /// The app version the native side reported, once registered.
  String? get appVersion => _registration?.appVersion;

  /// Posts the device now even when nothing changed, for example after the
  /// member came back from the system settings or the call checklist.
  /// True when the server has the state afterwards.
  Future<bool> forcePost() async {
    final registration = _registration;
    if (!_registered || registration == null) return false;
    _posted = null;
    _postedAt = null;
    return _post(registration);
  }

  /// Posts the device again when the notification permission or the call
  /// alert state changed since the last post, or the last post is older than
  /// [repostAfter]. Cheap when nothing changed.
  Future<void> refreshPermission() async {
    final registration = _registration;
    if (!_registered || registration == null) return;
    await _post(registration);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(refreshPermission().catchError((Object _) {}));
    }
  }

  void _observe() {
    if (_observing) return;
    _observing = true;
    WidgetsBinding.instance.addObserver(this);
  }

  void _unobserve() {
    if (!_observing) return;
    _observing = false;
    WidgetsBinding.instance.removeObserver(this);
  }

  Future<void> _stop() async {
    _generation++;
    _posted = null;
    _postedAt = null;
    _registration = null;
    _unobserve();
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    if (!_registered) return;
    _registered = false;
    await _messaging.unregister();
  }

  Future<String?> _readPermission() async {
    try {
      return await _permission?.call();
    } on Object {
      return null;
    }
  }

  Future<CallAlertsState?> _readCallAlerts() async {
    try {
      return await _callAlerts?.call();
    } on Object {
      return null;
    }
  }

  /// Posts [registration] unless the same state was posted less than
  /// [repostAfter] ago. True when the server has this state (posted now or
  /// before), false when there is nothing to post or the post failed.
  Future<bool> _post(PushRegistration registration) async {
    final generation = _generation;
    final permission = await _readPermission();
    final alerts = await _readCallAlerts();
    if (generation != _generation) return false;
    final key =
        '${registration.id}|${permission ?? ''}|${alerts?.channel ?? ''}'
        '|${alerts?.fullScreen ?? ''}';
    final postedAt = _postedAt;
    if (_posted == key &&
        postedAt != null &&
        _now().difference(postedAt) < repostAfter) {
      return true;
    }
    _posted = key;
    _postedAt = _now();
    try {
      await _devices.register(
        registration,
        notificationsPermission: permission,
        incomingCallChannel: alerts?.channel,
        fullScreenIntent: alerts?.fullScreen,
      );
      return true;
    } on Object {
      // Retried at the next session start, registration event or resume.
      if (_posted == key) {
        _posted = null;
        _postedAt = null;
      }
      return false;
    }
  }
}
