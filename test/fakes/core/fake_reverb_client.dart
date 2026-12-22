import 'dart:async';

import 'package:luvzy_app/core/realtime/reverb_client.dart';

/// Records what [RealtimeHub] asks of the socket client.
class FakeReverbClient implements ReverbClient {
  final eventController = StreamController<ReverbEvent>.broadcast();
  final reconnectedController = StreamController<void>.broadcast();
  final subscribed = <String>{};
  final unsubscribed = <String>[];
  int starts = 0;
  int stops = 0;
  bool running = false;

  @override
  Stream<ReverbEvent> get events => eventController.stream;

  @override
  Stream<void> get reconnected => reconnectedController.stream;

  @override
  Set<String> get channels => Set.unmodifiable(subscribed);

  @override
  bool get isConnected => running;

  @override
  bool get isRunning => running;

  /// Channels whose authorization "failed": connected, but not subscribed.
  final failedAuth = <String>{};

  @override
  bool isSubscribed(String channel) =>
      running && subscribed.contains(channel) && !failedAuth.contains(channel);

  @override
  Duration get maxBackoff => const Duration(seconds: 30);

  @override
  Duration get pongTimeout => const Duration(seconds: 30);

  @override
  Duration get closeTimeout => const Duration(seconds: 2);

  /// The `announceConnect` of each [start], in order.
  final announced = <bool>[];

  @override
  void start({bool announceConnect = false}) {
    starts++;
    announced.add(announceConnect);
    running = true;
  }

  @override
  Future<void> stop() async {
    stops++;
    running = false;
    subscribed.clear();
  }

  @override
  Future<void> subscribe(String channel) async => subscribed.add(channel);

  @override
  void unsubscribe(String channel) {
    subscribed.remove(channel);
    unsubscribed.add(channel);
  }

  @override
  Future<void> dispose() async {
    await eventController.close();
    await reconnectedController.close();
  }
}
