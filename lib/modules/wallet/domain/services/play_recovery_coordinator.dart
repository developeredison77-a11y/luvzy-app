import 'dart:async';

import '../services/play_billing.dart';
import '../services/play_billing_flags.dart';
import '../usecases/recover_play_purchases.dart';

/// The app's one Google Play purchase recovery: sends the purchases Play
/// still lists for this member to the server (see [RecoverPlayPurchases]).
///
/// It lives for the whole app (not for one page), so a purchase started on
/// Home, or one Play completes while no wallet page is open, is recovered
/// too. It runs at most one recovery at a time, throttles automatic runs,
/// queues one forced run requested meanwhile, and leaves a purchase whose
/// flow is still open to that flow. Pages listen to [results].
///
/// Recovery is on only while it knows this member's Play account id and the
/// server sells through Play ([configure], [learnAccount]) on Android. Only
/// then does it listen to Play's purchase updates (the native channel exists
/// on Android builds that sell through Play, nowhere else). [reset] drops all
/// of it when the session ends or changes.
///
/// The module injects the platform name and the foreground changes, so this
/// class stays free of Flutter and the HTTP client.
class PlayRecoveryCoordinator {
  PlayRecoveryCoordinator({
    required RecoverPlayPurchases recover,
    required PlayPurchaseActivity activity,
    required String Function() platformName,
    Stream<PlayBillingEvent> Function()? playEvents,
    Stream<bool>? foreground,
    PlayBillingServerFlags? flags,
    DateTime Function() now = DateTime.now,
    this.interval = const Duration(seconds: 60),
  }) : _recover = recover,
       _activity = activity,
       _playEvents = playEvents,
       _foreground = foreground,
       _flags = flags,
       _platformName = platformName,
       _now = now {
    _idle = activity.idle.listen((_) => _onFlowsIdle());
  }

  final RecoverPlayPurchases _recover;
  final PlayPurchaseActivity _activity;

  /// Opens Play's purchase update stream; called only once recovery is on.
  final Stream<PlayBillingEvent> Function()? _playEvents;
  final Stream<bool>? _foreground;
  final PlayBillingServerFlags? _flags;
  final String Function() _platformName;
  final DateTime Function() _now;

  /// The least time between two automatic runs.
  final Duration interval;

  final _results = StreamController<PlayRecoverySummary>.broadcast();
  late final StreamSubscription<void> _idle;
  StreamSubscription<PlayBillingEvent>? _eventsSubscription;
  StreamSubscription<bool>? _lifecycleSubscription;

  int? _userId;
  String? _accountId;
  bool _playBilling = false;
  bool _started = false;
  bool _running = false;
  bool _runAgain = false;

  /// A forced run was asked for while it could not run (a flow was open, or
  /// the account id was not known yet).
  bool _deferred = false;
  DateTime? _lastRun;

  /// Counts [reset]s: a run that started before one reports to nobody.
  int _generation = 0;
  bool _closed = false;

  /// What each run found. Never errors.
  Stream<PlayRecoverySummary> get results => _results.stream;

  bool get _enabled =>
      _playBilling &&
      (_accountId?.isNotEmpty ?? false) &&
      _platformName() == 'android';

  /// Follows the app returning to the foreground, and (once recovery is on)
  /// Play purchase updates. Safe to call again.
  void start() {
    if (_closed || _started) return;
    _started = true;
    _lifecycleSubscription = _foreground?.listen((foreground) {
      if (foreground) request();
    });
    _syncEvents();
  }

  /// Listens to Play's purchase updates while recovery is on, and stops when
  /// it is not. A failure to open the channel never escapes.
  void _syncEvents() {
    if (_closed) return;
    if (!_started || !_enabled) {
      final old = _eventsSubscription;
      _eventsSubscription = null;
      if (old != null) unawaited(old.cancel());
      return;
    }
    final open = _playEvents;
    if (_eventsSubscription != null || open == null) return;
    try {
      _eventsSubscription = open().listen((event) {
        if (event is PlayPurchasesUpdated &&
            event.responseCode == PlayResponseCode.ok &&
            event.purchases.isNotEmpty) {
          // A purchase flow that is open handles its own purchase.
          if (!_activity.isActive) request(force: true);
        }
      }, onError: (Object _) {});
    } on Object {
      _eventsSubscription = null;
    }
  }

  /// What the server said in a wallet summary: whether it sells through Play
  /// and this member's Play account id.
  void configure({
    required bool playBillingEnabled,
    required String? playAccountId,
  }) {
    _playBilling = playBillingEnabled;
    _flags?.playBillingEnabled = playBillingEnabled;
    if (playAccountId != null && playAccountId.isNotEmpty) {
      _accountId = playAccountId;
    } else if (!playBillingEnabled) {
      _accountId = null;
    }
    _syncEvents();
    _runDeferred();
  }

  /// The account id of a Play order the server created for this member (the
  /// server sells through Play, or it would not have created one).
  void learnAccount(String playAccountId) {
    if (playAccountId.isEmpty) return;
    _accountId = playAccountId;
    _playBilling = true;
    _flags?.playBillingEnabled = true;
    _syncEvents();
    _runDeferred();
  }

  /// Starts one recovery run unless one is in flight (then a forced request
  /// runs again right after) or, for an automatic request, one ran recently.
  /// With a purchase flow open the request waits for it to end.
  void request({bool force = false}) {
    if (_closed) return;
    if (!_enabled) {
      // The account id may still arrive (a summary load, a Play order).
      if (force) _deferred = true;
      return;
    }
    if (_activity.isActive) {
      if (force) _deferred = true;
      return;
    }
    if (_running) {
      if (force) _runAgain = true;
      return;
    }
    final now = _now();
    final last = _lastRun;
    if (!force && last != null && now.difference(last) < interval) return;
    _running = true;
    _lastRun = now;
    final generation = _generation;
    final account = _accountId!;
    unawaited(() async {
      PlayRecoverySummary summary;
      try {
        summary = await _recover(
          playAccountId: account,
          // A reset (another member, sign out) ends the run at its next step.
          isCurrent: () => !_closed && generation == _generation,
        );
      } on Exception {
        summary = const PlayRecoverySummary(failed: 1);
      }
      _running = false;
      if (_closed) return;
      // A run that started before a reset belongs to the old member: its
      // answer is not for the new one.
      if (generation == _generation) _results.add(summary);
      if (_runAgain) {
        _runAgain = false;
        request(force: true);
      }
      _runDeferred();
    }());
  }

  void _runDeferred() {
    if (!_deferred || !_enabled || _activity.isActive) return;
    _deferred = false;
    request(force: true);
  }

  void _onFlowsIdle() => _runDeferred();

  /// Tells which member the session is for. A different one than before
  /// resets everything of the last one; returns true then.
  bool bindUser(int userId) {
    final changed = _userId != null && _userId != userId;
    if (changed) reset();
    _userId = userId;
    return changed;
  }

  /// Forgets the member: the account id, the throttle and every queued run.
  /// The open purchase flows are forgotten too.
  void reset() {
    _generation++;
    _userId = null;
    _accountId = null;
    _playBilling = false;
    _flags?.playBillingEnabled = false;
    _runAgain = false;
    _deferred = false;
    _lastRun = null;
    _activity.reset();
    _syncEvents();
  }

  Future<void> dispose() async {
    _closed = true;
    await _idle.cancel();
    await _eventsSubscription?.cancel();
    await _lifecycleSubscription?.cancel();
    await _results.close();
  }
}
