import 'dart:async';

import '../api/session_signal.dart';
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
class RealtimeHub {
  RealtimeHub({
    required ReverbClient client,
    required Stream<SessionSignal> sessionSignals,
    this.debounce = const Duration(milliseconds: 300),
  }) : _client = client {
    _eventSubscription = client.events.listen(_onEvent);
    _signalSubscription = sessionSignals.listen((signal) {
      if (signal is SessionExpired) unawaited(stop());
    });
  }

  final ReverbClient _client;
  final Duration debounce;
  final _updates = StreamController<Set<RealtimeResource>>.broadcast();
  final Set<RealtimeResource> _pending = {};
  late final StreamSubscription<ReverbEvent> _eventSubscription;
  late final StreamSubscription<SessionSignal> _signalSubscription;
  Timer? _debounceTimer;
  String? _userChannel;
  String? _membersChannel;

  /// Batches of changed resources.
  Stream<Set<RealtimeResource>> get updates => _updates.stream;

  /// Fires after the socket came back from a drop.
  Stream<void> get reconnected => _client.reconnected;

  /// Fires when any of [resources] changed, or after a reconnect (updates may
  /// have been missed).
  Stream<void> changesOf(Set<RealtimeResource> resources) {
    late final StreamController<void> controller;
    final subscriptions = <StreamSubscription<Object?>>[];
    controller = StreamController<void>.broadcast(
      onListen: () {
        subscriptions
          ..add(
            updates.listen((changed) {
              if (changed.any(resources.contains)) controller.add(null);
            }),
          )
          ..add(reconnected.listen((_) => controller.add(null)));
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        subscriptions.clear();
      },
    );
    return controller.stream;
  }

  /// Starts (or updates) the session's subscriptions. Safe to call again
  /// when the account becomes active: the role channel follows
  /// [membersChannel].
  Future<void> start({
    required int userId,
    required String role,
    required bool membersChannel,
  }) async {
    final user = 'private-App.Models.User.$userId';
    if (_userChannel != null && _userChannel != user) await stop();
    _userChannel = user;
    await _client.subscribe(user);
    final members = const {'boy', 'girl'}.contains(role)
        ? 'private-App.Members.$role'
        : null;
    final previous = _membersChannel;
    if (previous != null && (!membersChannel || previous != members)) {
      _client.unsubscribe(previous);
      _membersChannel = null;
    }
    if (membersChannel && members != null) {
      _membersChannel = members;
      await _client.subscribe(members);
    }
    _client.start();
  }

  /// Ends the session's subscriptions and disconnects.
  Future<void> stop() async {
    _userChannel = null;
    _membersChannel = null;
    _debounceTimer?.cancel();
    _pending.clear();
    await _client.stop();
  }

  Future<void> dispose() async {
    await stop();
    await _eventSubscription.cancel();
    await _signalSubscription.cancel();
    await _updates.close();
  }

  void _onEvent(ReverbEvent event) {
    final raw = event.data['resources'];
    if (raw is! List) return;
    final resources = raw
        .map(RealtimeResource.fromWire)
        .whereType<RealtimeResource>();
    if (resources.isEmpty) return;
    _pending.addAll(resources);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () {
      if (_pending.isEmpty || _updates.isClosed) return;
      _updates.add(Set.unmodifiable(Set.of(_pending)));
      _pending.clear();
    });
  }
}
