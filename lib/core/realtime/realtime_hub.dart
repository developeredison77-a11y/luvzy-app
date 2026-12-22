import 'dart:async';

import '../api/session_signal.dart';
import '../lifecycle/app_lifecycle.dart';
import 'realtime_resource.dart';
import 'reverb_client.dart';

/// The member's live page updates.
///
/// Subscribes `App.Models.User.{id}` for the whole session and
/// `App.Members.{role}` only while the account is fully active. Collects the
/// `resources` of each `member.page.updated` event and reports them in
/// batches ([debounce], 300 ms by default). Repositories expose
/// [changesOf] to their blocs; polling fallbacks stay in place for when the
/// socket is unavailable.
///
/// `member.page.updated` may also carry `members`, a list of
/// `{id, online}` presence changes. They are merged per member (last value
/// wins) and reported on [presence] with the resource batch, before the
/// change notification of the same event.
class RealtimeHub {
  RealtimeHub({
    required ReverbClient client,
    required Stream<SessionSignal> sessionSignals,
    this.debounce = const Duration(milliseconds: 300),
    this.onSessionEnded,
    AppLifecycle? lifecycle,
    bool Function()? callInProgress,
    this.backgroundStopDelay = const Duration(seconds: 45),
  }) : _client = client,
       _lifecycle = lifecycle,
       _callInProgress = callInProgress {
    _eventSubscription = client.events.listen(_onEvent);
    _reconnectSubscription = client.reconnected.listen((_) => _onReconnect());
    _signalSubscription = sessionSignals.listen((signal) {
      if (signal is SessionExpired) unawaited(stop());
    });
    _lifecycleSubscription = lifecycle?.changes.listen(_onForeground);
  }

  final ReverbClient _client;
  final AppLifecycle? _lifecycle;
  final bool Function()? _callInProgress;
  final Duration debounce;

  /// How long the app may stay in the background before the socket closes.
  final Duration backgroundStopDelay;

  /// Called when the server pushes `member.session.ended` (an admin suspended
  /// the account or removed its verification) with its `code` and `message`.
  /// The app wires it to the same path a 401 takes.
  final Future<void> Function({String? code, String? message})? onSessionEnded;
  final _updates = StreamController<Set<RealtimeResource>>.broadcast();
  final _presence = StreamController<Map<int, bool>>.broadcast();
  final _flushes = StreamController<_Flush>.broadcast();
  final Set<RealtimeResource> _pending = {};
  final Set<RealtimeResource> _pendingOwn = {};
  final Map<int, bool> _pendingPresence = {};
  bool _pendingReconnect = false;
  late final StreamSubscription<ReverbEvent> _eventSubscription;
  late final StreamSubscription<void> _reconnectSubscription;
  late final StreamSubscription<SessionSignal> _signalSubscription;
  StreamSubscription<bool>? _lifecycleSubscription;
  Timer? _debounceTimer;
  String? _userChannel;
  String? _membersChannel;

  // The session being served (null: signed out), kept while the socket is
  // closed for the background so a resume can open it again.
  _Session? _session;
  bool _suspended = false;

  // The next socket open follows a background stop: it announces itself.
  bool _announceOnOpen = false;

  // The socket was opened to announce itself; the announce has not arrived.
  bool _announceInFlight = false;
  bool _disposed = false;
  Timer? _backgroundTimer;

  // Suspends and resumes run one after the other, so a resume that comes
  // while the socket is still closing waits for the close.
  Future<void> _transitions = Future<void>.value();

  /// Batches of changed resources.
  Stream<Set<RealtimeResource>> get updates => _updates.stream;

  /// Batches of member presence changes (member id -> online), delivered
  /// with, and before, the resource batch of the same event.
  Stream<Map<int, bool>> get presence => _presence.stream;

  /// Fires after the socket came back from a drop.
  Stream<void> get reconnected => _client.reconnected;

  /// Whether the hub closed the socket in the background and its announced
  /// reconnect (which refreshes every watcher) is still to come: the socket
  /// is closed, or opened and not connected yet. False when the socket never
  /// opens (no Reverb configuration), because then no announce can arrive.
  bool get reopenPending =>
      _suspended ||
      _announceOnOpen ||
      (_announceInFlight && _client.isRunning);

  /// Whether hints can arrive now: the socket is connected and the member's
  /// own channel is subscribed (watchers poll slowly, or not at all, while it
  /// is). A connected socket whose channel authorization failed delivers
  /// nothing, so it does not count.
  bool get isLive {
    final channel = _userChannel;
    return channel != null &&
        _client.isConnected &&
        _client.isSubscribed(channel);
  }

  /// Fires only when the server announced a change to one of [resources]: no
  /// trigger on reconnect, for events that must not fire on a guess.
  Stream<void> updatesOf(Set<RealtimeResource> resources) =>
      updates.where((changed) => changed.any(resources.contains)).map((_) {});

  /// Fires when any of [resources] changed, or after a reconnect (updates may
  /// have been missed). A reconnect goes through the same debounce as events,
  /// so a watcher emits once per batch.
  ///
  /// With [ownChannelOnly], only hints that arrived on the member's own
  /// private channel count: for watchers of the member's own data, which the
  /// shared members channel (hints about other members) must not wake.
  ///
  /// [presenceBatches] filters batches that are only a member's presence
  /// change (see [presenceFanout]); a reconnect is never one.
  Stream<void> changesOf(
    Set<RealtimeResource> resources, {
    bool ownChannelOnly = false,
    PresenceBatches presenceBatches = PresenceBatches.include,
  }) {
    late final StreamController<void> controller;
    StreamSubscription<_Flush>? subscription;
    controller = StreamController<void>.broadcast(
      onListen: () {
        subscription = _flushes.stream.listen((flush) {
          final presenceOnly = !flush.reconnected && flush.isPresenceOnly;
          if (presenceBatches == PresenceBatches.exclude && presenceOnly) {
            return;
          }
          if (presenceBatches == PresenceBatches.only && !presenceOnly) return;
          final changed = ownChannelOnly ? flush.own : flush.all;
          if (flush.reconnected || changed.any(resources.contains)) {
            controller.add(null);
          }
        });
      },
      onCancel: () async {
        await subscription?.cancel();
        subscription = null;
      },
    );
    return controller.stream;
  }

  /// Starts (or updates) the session's subscriptions. Safe to call again
  /// when the account becomes active: the role channel follows
  /// [membersChannel].
  ///
  /// While the app is in the background with the socket closed (see
  /// [backgroundStopDelay]) the session is only remembered; the socket opens
  /// when the app comes back.
  Future<void> start({
    required int userId,
    required String role,
    required bool membersChannel,
  }) async {
    final session = _Session(userId, role, membersChannel);
    _session = session;
    if (_suspended && !_inForeground) return;
    _suspended = false;
    await _open(session);
    if (!_inForeground) _armBackgroundStop();
  }

  /// Ends the session's subscriptions and disconnects.
  Future<void> stop() {
    _session = null;
    _suspended = false;
    _announceOnOpen = false;
    _announceInFlight = false;
    _backgroundTimer?.cancel();
    _backgroundTimer = null;
    return _teardown();
  }

  Future<void> dispose() async {
    _disposed = true;
    await _lifecycleSubscription?.cancel();
    await stop();
    await _eventSubscription.cancel();
    await _reconnectSubscription.cancel();
    await _signalSubscription.cancel();
    await _flushes.close();
    await _updates.close();
    await _presence.close();
  }

  bool get _inForeground => _lifecycle?.isForeground ?? true;

  /// Opens (or updates) the socket for [session]. The client announces its
  /// connection when a background stop made it miss updates
  /// ([_announceOnOpen]); the flag survives until a socket really opens.
  Future<void> _open(_Session session) async {
    final user = 'private-App.Models.User.${session.userId}';
    if (_userChannel != null && _userChannel != user) await _teardown();
    _userChannel = user;
    await _client.subscribe(user);
    if (_superseded(session)) return;
    final members = const {'boy', 'girl'}.contains(session.role)
        ? 'private-App.Members.${session.role}'
        : null;
    final previous = _membersChannel;
    if (previous != null && (!session.membersChannel || previous != members)) {
      _client.unsubscribe(previous);
      _membersChannel = null;
    }
    if (session.membersChannel && members != null) {
      _membersChannel = members;
      await _client.subscribe(members);
      if (_superseded(session)) return;
    }
    final announce = _announceOnOpen;
    _announceOnOpen = false;
    if (announce) _announceInFlight = true;
    _client.start(announceConnect: announce);
  }

  /// A stop (background, sign-out, dispose) or a newer [start] came in while
  /// [_open] was awaiting: this open must not start the socket, and the
  /// subscriptions it just made are dropped again.
  bool _superseded(_Session session) {
    if (_disposed || _session == null || _suspended) {
      _client.unsubscribe('private-App.Models.User.${session.userId}');
      if (const {'boy', 'girl'}.contains(session.role)) {
        _client.unsubscribe('private-App.Members.${session.role}');
      }
      _userChannel = null;
      _membersChannel = null;
      return true;
    }
    return !identical(_session, session);
  }

  Future<void> _teardown() async {
    _userChannel = null;
    _membersChannel = null;
    _debounceTimer?.cancel();
    _pending.clear();
    _pendingOwn.clear();
    _pendingPresence.clear();
    _pendingReconnect = false;
    await _client.stop();
  }

  // ---- App lifecycle ----

  void _onForeground(bool foreground) {
    if (foreground) {
      _backgroundTimer?.cancel();
      _backgroundTimer = null;
      _enqueue(_resume);
    } else if (_session != null && !_suspended) {
      _armBackgroundStop();
    }
  }

  void _armBackgroundStop() {
    _backgroundTimer?.cancel();
    _backgroundTimer = Timer(backgroundStopDelay, () {
      _backgroundTimer = null;
      _enqueue(_suspend);
    });
  }

  void _enqueue(Future<void> Function() transition) {
    _transitions = _transitions.then((_) => transition()).catchError((
      Object _,
    ) {
      // A failed close or open is retried by the next transition.
    });
  }

  /// Closes the socket after the delay in the background. The call state is
  /// read now, not when the timer was armed: while a call rings or runs the
  /// socket stays, and the check repeats every [backgroundStopDelay] for as
  /// long as the app stays in the background.
  Future<void> _suspend() async {
    if (_disposed || _session == null || _suspended || _inForeground) return;
    if (_callInProgress?.call() ?? false) {
      _armBackgroundStop();
      return;
    }
    _suspended = true;
    _announceOnOpen = true;
    _announceInFlight = false;
    await _teardown();
  }

  /// Opens the socket again after a suspend. The client announces the
  /// connection (see [ReverbClient.start]), so every watcher refreshes once:
  /// hints were missed while it was closed.
  Future<void> _resume() async {
    final session = _session;
    if (_disposed || session == null || !_suspended || !_inForeground) return;
    _suspended = false;
    await _open(session);
  }

  void _onEvent(ReverbEvent event) {
    if (event.event == _sessionEnded) {
      if (event.channel == _userChannel) _endSession(event.data);
      return;
    }
    final raw = event.data['resources'];
    final resources = raw is List
        ? raw.map(RealtimeResource.fromWire).whereType<RealtimeResource>()
        : const <RealtimeResource>[];
    final members = event.event == _pageUpdated
        ? _parseMembers(event.data['members'])
        : const <int, bool>{};
    if (resources.isEmpty && members.isEmpty) return;
    _pending.addAll(resources);
    if (event.channel == _userChannel) _pendingOwn.addAll(resources);
    _pendingPresence.addAll(members);
    _schedule();
  }

  /// A reconnect may have missed anything: every watcher refreshes, once, with
  /// the batch of the debounce window it falls into.
  void _onReconnect() {
    _announceInFlight = false;
    _pendingReconnect = true;
    _schedule();
  }

  void _schedule() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, _flush);
  }

  void _endSession(Map<String, Object?> data) {
    final code = data['code'];
    final message = data['message'];
    unawaited(
      onSessionEnded?.call(
        code: code is String && code.isNotEmpty ? code : null,
        message: message is String && message.trim().isNotEmpty
            ? message.trim()
            : null,
      ),
    );
  }

  void _flush() {
    if (_presence.isClosed || _updates.isClosed) return;
    if (_pendingPresence.isNotEmpty) {
      _presence.add(Map.unmodifiable(Map.of(_pendingPresence)));
      _pendingPresence.clear();
    }
    final flush = _Flush(
      all: Set.unmodifiable(Set.of(_pending)),
      own: Set.unmodifiable(Set.of(_pendingOwn)),
      reconnected: _pendingReconnect,
    );
    _pending.clear();
    _pendingOwn.clear();
    _pendingReconnect = false;
    if (flush.all.isNotEmpty) _updates.add(flush.all);
    if (flush.all.isNotEmpty || flush.reconnected) _flushes.add(flush);
  }

  /// Keeps only `{id: int > 0, online: bool}` entries; anything else is
  /// skipped silently. The last entry of a member wins.
  static Map<int, bool> _parseMembers(Object? raw) {
    if (raw is! List) return const {};
    final result = <int, bool>{};
    for (final entry in raw) {
      if (entry is! Map) continue;
      final id = entry['id'];
      final online = entry['online'];
      if (id is int && id > 0 && online is bool) result[id] = online;
    }
    return result;
  }
}

/// One debounced batch: every changed resource, those that came on the
/// member's own channel, and whether the socket came back meanwhile.
class _Flush {
  const _Flush({
    required this.all,
    required this.own,
    required this.reconnected,
  });

  final Set<RealtimeResource> all;
  final Set<RealtimeResource> own;
  final bool reconnected;

  /// Only `presence` and the pages a presence change refreshes (the server
  /// sends all of [presenceFanout] when a member goes online or offline).
  bool get isPresenceOnly =>
      all.contains(RealtimeResource.presence) &&
      all.every(presenceFanout.contains);
}

/// What [RealtimeHub.start] was asked for.
class _Session {
  const _Session(this.userId, this.role, this.membersChannel);

  final int userId;
  final String role;
  final bool membersChannel;
}

/// What a watcher does with batches that only report a presence change.
enum PresenceBatches { include, exclude, only }

/// The resources the server sends together for a member's presence change.
const presenceFanout = {
  RealtimeResource.presence,
  RealtimeResource.explore,
  RealtimeResource.calls,
  RealtimeResource.home,
};

const _pageUpdated = 'member.page.updated';
const _sessionEnded = 'member.session.ended';
