import 'dart:async';

/// Whether an audio/video call is ringing, being set up, running or ending,
/// and when that changes. Built from the call blocs in
/// `injection_container.dart`, so features that must never interrupt a call
/// (the app status gate) or must end one (the developer options gate) do not
/// depend on the calls module.
class CallActivity {
  CallActivity({
    required bool Function() inProgress,
    required Iterable<Stream<Object?>> triggers,
    required void Function() end,
  }) : _inProgress = inProgress,
       _end = end {
    _changes = StreamController<bool>.broadcast(
      onListen: () {
        _last = _inProgress();
        _subscriptions = [
          for (final trigger in triggers) trigger.listen((_) => _check()),
        ];
      },
      onCancel: () async {
        for (final subscription in _subscriptions) {
          await subscription.cancel();
        }
        _subscriptions = const [];
      },
    );
  }

  final bool Function() _inProgress;
  final void Function() _end;
  late final StreamController<bool> _changes;
  List<StreamSubscription<Object?>> _subscriptions = const [];
  bool _last = false;

  /// True while a call is in progress.
  bool get isInProgress => _inProgress();

  /// Fires with the new value whenever [isInProgress] flips.
  Stream<bool> get changes => _changes.stream;

  /// Ends whatever call is ringing, being placed or running (decline, cancel
  /// or hang up, through the calls module).
  void endAll() => _end();

  void _check() {
    final now = _inProgress();
    if (now == _last) return;
    _last = now;
    if (!_changes.isClosed) _changes.add(now);
  }
}
