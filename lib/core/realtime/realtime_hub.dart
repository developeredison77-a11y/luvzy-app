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
  }) : _client = client {
    _eventSubscription = client.events.listen(_onEvent);
    _signalSubscription = sessionSignals.listen((signal) {
      if (signal is SessionExpired) unawaited(stop());
    });
  }

  final ReverbClient _client;
  final Duration debounce;

  /// Called when the server pushes `member.session.ended` (an admin suspended
  /// the account or removed its verification) with its `code` and `message`.
  /// The app wires it to the same path a 401 takes.
  final Future<void> Function({String? code, String? message})? onSessionEnded;
  final _updates = StreamController<Set<RealtimeResource>>.broadcast();
  final _presence = StreamController<Map<int, bool>>.broadcast();
  final Set<RealtimeResource> _pending = {};
  final Map<int, bool> _pendingPresence = {};
  late final StreamSubscription<ReverbEvent> _eventSubscription;
  late final StreamSubscription<SessionSignal> _signalSubscription;
  Timer? _debounceTimer;
  String? _userChannel;
  String? _membersChannel;

  /// Batches of changed resources.
  Stream<Set<RealtimeResource>> get updates => _updates.stream;

  /// Batches of member presence changes (member id -> online), delivered
  /// with, and before, the resource batch of the same event.
  Stream<Map<int, bool>> get presence => _presence.stream;

  /// Fires after the socket came back from a drop.
  Stream<void> get reconnected => _client.reconnected;

  /// Fires only when the server announced a change to one of [resources]: no
  /// trigger on reconnect, for events that must not fire on a guess.
  Stream<void> updatesOf(Set<RealtimeResource> resources) =>
      updates.where((changed) => changed.any(resources.contains)).map((_) {});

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
    _pendingPresence.clear();
    await _client.stop();
  }

  Future<void> dispose() async {
    await stop();
    await _eventSubscription.cancel();
    await _signalSubscription.cancel();
    await _updates.close();
    await _presence.close();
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
    _pendingPresence.addAll(members);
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
    if (_pending.isNotEmpty) {
      _updates.add(Set.unmodifiable(Set.of(_pending)));
      _pending.clear();
    }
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

const _pageUpdated = 'member.page.updated';
const _sessionEnded = 'member.session.ended';
