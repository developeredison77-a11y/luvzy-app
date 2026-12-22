import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../api/api_exception.dart';
import '../api/api_support.dart';
import '../api/dio_api_client.dart';
import '../config/app_env.dart';

/// Opens the socket. Replaced in tests by a fake channel.
typedef SocketConnector =
    WebSocketChannel Function(Uri uri, Map<String, Object> headers);

WebSocketChannel _connectIo(Uri uri, Map<String, Object> headers) =>
    IOWebSocketChannel.connect(uri, headers: headers);

/// One event received on a subscribed channel.
class ReverbEvent extends Equatable {
  const ReverbEvent({
    required this.channel,
    required this.event,
    required this.data,
  });

  final String channel;
  final String event;

  /// The event payload (decoded from the JSON string the server sends).
  final Map<String, Object?> data;

  @override
  List<Object?> get props => [channel, event, data];
}

/// Pusher-protocol (v7) client for Laravel Reverb with private channels.
///
/// - Connects to `$scheme://$host:$port/app/$key?protocol=7&client=dart&version=1.0`
///   with the configured `Origin` header.
/// - Answers server pings and pings the server after `activity_timeout`
///   seconds of silence; no pong within [pongTimeout] reconnects.
/// - Private channels are authorized through `POST /api/broadcasting/auth`
///   with the member's token, and re-subscribed after every reconnect.
/// - Error codes 4000-4099 stop for good, 4100-4199 reconnect with backoff,
///   4200-4299 reconnect at once. Backoff grows 1 s → 30 s with jitter.
/// - Stops when channel auth says the token is no longer valid.
class ReverbClient {
  ReverbClient({
    required DioApiClient api,
    required AppEnv env,
    SocketConnector? connect,
    Random? random,
    this.pongTimeout = const Duration(seconds: 30),
    this.maxBackoff = const Duration(seconds: 30),
    this.closeTimeout = const Duration(seconds: 2),
    bool requireSecure = kReleaseMode,
  }) : _api = api,
       _env = env,
       _connect = connect ?? _connectIo,
       _random = random ?? Random(),
       _requireSecure = requireSecure;

  final DioApiClient _api;
  final AppEnv _env;
  final SocketConnector _connect;
  final Random _random;

  /// Release builds refuse a plain `ws://` socket (never opened, never retried).
  final bool _requireSecure;
  final Duration pongTimeout;
  final Duration maxBackoff;

  /// How long closing waits for the socket to finish closing.
  final Duration closeTimeout;

  final _events = StreamController<ReverbEvent>.broadcast();
  final _reconnected = StreamController<void>.broadcast();

  /// Private channel names (with the `private-` prefix) to keep subscribed.
  final Set<String> _channels = {};

  /// Channels the server confirmed on the current connection.
  final Set<String> _confirmed = {};

  /// A failed authorization (timeout, 5xx, 429) is retried quickly with
  /// these delays, then every [_authRetrySlowDelay] while the connection lives.
  static const _authRetryDelays = [
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(seconds: 45),
  ];
  static const _authRetrySlowDelay = Duration(seconds: 60);
  final Map<String, Timer> _authRetries = {};
  final Map<String, int> _authAttempts = {};

  WebSocketChannel? _socket;
  StreamSubscription<Object?>? _subscription;
  String? _socketId;
  Timer? _activityTimer;
  Timer? _pongTimer;
  Timer? _reconnectTimer;
  Duration _activityTimeout = const Duration(seconds: 120);
  int _attempt = 0;
  int _generation = 0;
  bool _running = false;
  bool _everConnected = false;

  /// Events on subscribed channels (protocol events are handled here).
  Stream<ReverbEvent> get events => _events.stream;

  /// Fires when the connection is re-established after a drop. Listeners
  /// reload, because updates may have been missed meanwhile.
  Stream<void> get reconnected => _reconnected.stream;

  bool get isRunning => _running;
  bool get isConnected => _socketId != null;

  /// Whether the server confirmed the subscription to [channel] on the
  /// current connection (a connected socket whose channel authorization
  /// failed receives nothing).
  bool isSubscribed(String channel) =>
      isConnected && _confirmed.contains(channel);

  /// Channels this client keeps subscribed.
  Set<String> get channels => Set.unmodifiable(_channels);

  /// Connects (no-op without Reverb configuration or when already running).
  ///
  /// With [announceConnect] the first connection also fires [reconnected]:
  /// the socket was down on purpose (the app was in the background), so
  /// updates may have been missed.
  void start({bool announceConnect = false}) {
    if (_running || !_env.realtimeConfigured) return;
    if (_requireSecure && _env.socketScheme != 'wss') return;
    _running = true;
    _everConnected = announceConnect;
    _open();
  }

  /// Disconnects and forgets all channels.
  Future<void> stop() async {
    _running = false;
    _channels.clear();
    _attempt = 0;
    _everConnected = false;
    await _closeSocket();
  }

  /// Keeps [channel] subscribed (authorizing it now when connected).
  Future<void> subscribe(String channel) async {
    if (!_channels.add(channel)) return;
    if (_socketId != null) await _authorize(channel);
  }

  void unsubscribe(String channel) {
    _confirmed.remove(channel);
    _authRetries.remove(channel)?.cancel();
    _authAttempts.remove(channel);
    if (_channels.remove(channel) && _socketId != null) {
      _send('pusher:unsubscribe', {'channel': channel});
    }
  }

  Future<void> dispose() async {
    await stop();
    await _events.close();
    await _reconnected.close();
  }

  // ---- Connection ----

  Uri get _uri => Uri.parse(
    '${_env.socketScheme}://${_env.reverbHost}:${_env.reverbPort}'
    '/app/${_env.reverbAppKey}?protocol=7&client=dart&version=1.0',
  );

  void _open() {
    final generation = ++_generation;
    final WebSocketChannel socket;
    try {
      socket = _connect(_uri, {'Origin': _env.socketOrigin});
    } on Object {
      _scheduleReconnect();
      return;
    }
    _socket = socket;
    unawaited(socket.ready.then((_) {}, onError: (Object _) {}));
    _subscription = socket.stream.listen(
      (message) {
        if (generation == _generation) _onMessage(message);
      },
      onError: (Object _) {
        if (generation == _generation) _onClosed(socket.closeCode);
      },
      onDone: () {
        if (generation == _generation) _onClosed(socket.closeCode);
      },
      cancelOnError: true,
    );
  }

  Future<void> _closeSocket() async {
    _generation++;
    _socketId = null;
    _confirmed.clear();
    for (final timer in _authRetries.values) {
      timer.cancel();
    }
    _authRetries.clear();
    _authAttempts.clear();
    _activityTimer?.cancel();
    _pongTimer?.cancel();
    _reconnectTimer?.cancel();
    final subscription = _subscription;
    final socket = _socket;
    _subscription = null;
    _socket = null;
    if (subscription != null) unawaited(subscription.cancel());
    if (socket == null) return;
    try {
      await socket.sink.close().timeout(closeTimeout);
    } on Object {
      // The connection is dead (for example the network went away while the
      // phone slept) and may never finish closing: it is dropped, so a stop,
      // and the reopen queued behind it, are not blocked. Its events are
      // already ignored (the generation moved on).
    }
  }

  void _onClosed(int? code) {
    _socketId = null;
    if (!_running) return;
    if (code != null && code >= 4000 && code <= 4099) {
      unawaited(stop());
      return;
    }
    _scheduleReconnect(immediate: code != null && code >= 4200 && code <= 4299);
  }

  void _scheduleReconnect({bool immediate = false}) {
    if (!_running) return;
    unawaited(_closeSocket());
    final delay = immediate ? Duration.zero : _backoff();
    _reconnectTimer = Timer(delay, () {
      if (_running) _open();
    });
  }

  /// 1, 2, 4 … seconds up to [maxBackoff], plus up to 20 % jitter (capped).
  Duration _backoff() {
    final seconds = min(maxBackoff.inSeconds, 1 << min(_attempt, 5));
    _attempt++;
    final ms = (seconds * 1000 * (1 + 0.2 * _random.nextDouble())).round();
    return Duration(milliseconds: min(ms, maxBackoff.inMilliseconds));
  }

  // ---- Messages ----

  void _onMessage(Object? raw) {
    _restartActivityTimer();
    final message = _decodeMap(raw);
    final event = message['event'];
    if (event is! String) return;
    final data = _decodeMap(message['data']);
    switch (event) {
      case 'pusher:connection_established':
        _onEstablished(data);
      case 'pusher:ping':
        _send('pusher:pong', const {});
      case 'pusher:pong':
        _pongTimer?.cancel();
      case 'pusher_internal:subscription_succeeded':
        final channel = message['channel'];
        if (channel is String && _channels.contains(channel)) {
          _confirmed.add(channel);
        }
      case 'pusher:error':
        _onProtocolError(data['code']);
      default:
        final channel = message['channel'];
        if (channel is String &&
            !event.startsWith('pusher:') &&
            !event.startsWith('pusher_internal:')) {
          _events.add(ReverbEvent(channel: channel, event: event, data: data));
        }
    }
  }

  void _onEstablished(Map<String, Object?> data) {
    final socketId = data['socket_id'];
    if (socketId is! String || socketId.isEmpty) return;
    _socketId = socketId;
    final timeout = data['activity_timeout'];
    if (timeout is num && timeout > 0) {
      _activityTimeout = Duration(seconds: timeout.toInt());
    }
    _attempt = 0;
    _restartActivityTimer();
    if (_everConnected && !_reconnected.isClosed) _reconnected.add(null);
    _everConnected = true;
    for (final channel in List.of(_channels)) {
      unawaited(_authorize(channel));
    }
  }

  void _onProtocolError(Object? rawCode) {
    final code = rawCode is num ? rawCode.toInt() : null;
    if (code == null) return;
    if (code >= 4000 && code <= 4099) {
      unawaited(stop());
    } else if (code >= 4100 && code <= 4199) {
      _scheduleReconnect();
    } else if (code >= 4200 && code <= 4299) {
      _scheduleReconnect(immediate: true);
    }
  }

  void _restartActivityTimer() {
    _activityTimer?.cancel();
    if (_socketId == null) return;
    _activityTimer = Timer(_activityTimeout, () {
      _send('pusher:ping', const {});
      _pongTimer?.cancel();
      _pongTimer = Timer(pongTimeout, _scheduleReconnect);
    });
  }

  Future<void> _authorize(String channel) async {
    final socketId = _socketId;
    if (socketId == null) return;
    try {
      final response = await _api.postForm(
        ApiSupport.broadcastingAuthFor(_env.apiBaseUrl),
        {'socket_id': socketId, 'channel_name': channel},
      );
      if (socketId != _socketId || !_channels.contains(channel)) return;
      final auth = response['auth'];
      if (auth is! String || auth.isEmpty) return;
      _send('pusher:subscribe', {'auth': auth, 'channel': channel});
    } on ApiException catch (error) {
      switch (error.kind) {
        case ApiErrorKind.unauthenticated:
          await stop();
        case ApiErrorKind.forbidden:
          // Not allowed on this channel (for example a member channel while
          // the account is gated): not fatal for the others.
          _channels.remove(channel);
          _confirmed.remove(channel);
        default:
          // Transient (timeout, 5xx, 429): retried while this connection
          // lives. An answer for an old connection, or for a channel no
          // longer wanted, is ignored.
          if (socketId == _socketId && _channels.contains(channel)) {
            _retryAuthorize(channel, socketId);
          }
      }
    }
  }

  /// Retries after 5, 15 and 45 s, then every 60 s for as long as the
  /// connection lives and the channel is wanted (the timers are dropped with
  /// the socket, on stop and on unsubscribe).
  void _retryAuthorize(String channel, String socketId) {
    final attempt = _authAttempts[channel] ?? 0;
    final delay = attempt < _authRetryDelays.length
        ? _authRetryDelays[attempt]
        : _authRetrySlowDelay;
    _authAttempts[channel] = attempt + 1;
    _authRetries[channel]?.cancel();
    _authRetries[channel] = Timer(delay, () {
      _authRetries.remove(channel);
      if (socketId == _socketId && _channels.contains(channel)) {
        unawaited(_authorize(channel));
      }
    });
  }

  void _send(String event, Map<String, Object?> data) {
    _socket?.sink.add(jsonEncode({'event': event, 'data': data}));
  }

  /// Pusher sends `data` as a JSON string; accepts a map too.
  static Map<String, Object?> _decodeMap(Object? raw) {
    Object? value = raw;
    if (value is String) {
      try {
        value = jsonDecode(value);
      } on FormatException {
        return const {};
      }
    }
    return value is Map ? Map<String, Object?>.from(value) : const {};
  }
}
