import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

/// An in-memory socket: the test plays the server with [serverSend] and
/// [serverClose], and reads what the client sent in [sent].
class FakeWebSocketChannel implements WebSocketChannel {
  FakeWebSocketChannel(this.uri, this.headers);

  final Uri uri;
  final Map<String, Object> headers;
  final _incoming = StreamController<dynamic>();
  late final _FakeSink _sink = _FakeSink(this);

  /// Every message the client sent, decoded.
  final sent = <Map<String, Object?>>[];
  bool clientClosed = false;

  /// The connection is dead (the phone slept): closing never completes.
  bool closeHangs = false;

  @override
  int? closeCode;

  @override
  String? closeReason;

  @override
  String? get protocol => null;

  @override
  Future<void> get ready => Future.value();

  @override
  Stream<dynamic> get stream => _incoming.stream;

  @override
  WebSocketSink get sink => _sink;

  /// Events the client sent with [event].
  Iterable<Map<String, Object?>> sentEvents(String event) =>
      sent.where((message) => message['event'] == event);

  void serverSend(Map<String, Object?> message) {
    if (!_incoming.isClosed) _incoming.add(jsonEncode(message));
  }

  /// A Pusher event whose `data` is a JSON string, as Reverb sends it.
  void serverEvent(String event, Object? data, {String? channel}) => serverSend(
    {'event': event, 'data': jsonEncode(data), 'channel': ?channel},
  );

  void established({String socketId = '123.456', int activityTimeout = 30}) =>
      serverEvent('pusher:connection_established', {
        'socket_id': socketId,
        'activity_timeout': activityTimeout,
      });

  void serverClose([int? code]) {
    closeCode = code;
    if (!_incoming.isClosed) _incoming.close();
  }

  // The StreamChannel helpers (pipe, transform, …) are not used by the app.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSink implements WebSocketSink {
  _FakeSink(this._channel);

  final FakeWebSocketChannel _channel;
  final _done = Completer<void>();

  @override
  void add(dynamic data) => _channel.sent.add(
    Map<String, Object?>.from(jsonDecode(data as String) as Map),
  );

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<dynamic> stream) => stream.forEach(add);

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    _channel.clientClosed = true;
    if (_channel.closeHangs) return Completer<void>().future;
    if (!_done.isCompleted) _done.complete();
  }

  @override
  Future<void> get done => _done.future;
}

/// Records each socket the client opens.
class FakeSocketFactory {
  final sockets = <FakeWebSocketChannel>[];

  FakeWebSocketChannel get last => sockets.last;
  FakeWebSocketChannel get single => sockets.single;

  WebSocketChannel call(Uri uri, Map<String, Object> headers) {
    final socket = FakeWebSocketChannel(uri, headers);
    sockets.add(socket);
    return socket;
  }
}
