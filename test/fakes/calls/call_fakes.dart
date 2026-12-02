import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:luvzy_app/modules/calls/data/services/rtc_video_views.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:luvzy_app/modules/calls/domain/services/call_device_services.dart';
import 'package:luvzy_app/modules/calls/domain/services/rtc_engine.dart';

import '../core/fake_http_adapter.dart';

/// A [FakeHttpAdapter] that can hold back the answer for chosen paths until
/// released, to exercise in-flight request races.
class GatedHttpAdapter extends FakeHttpAdapter {
  final _gates = <String, Completer<void>>{};

  /// Every request path that reached the adapter, including held ones.
  final started = <String>[];

  /// Holds answers for [path] (without the API prefix) until [release].
  void hold(String path) => _gates[path] = Completer<void>();

  void release(String path) {
    final gate = _gates.remove(path);
    if (gate != null && !gate.isCompleted) gate.complete();
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path.replaceFirst('/api/mobile/v1', '');
    started.add(path);
    final gate = _gates[path];
    if (gate != null) await gate.future;
    return super.fetch(options, requestStream, cancelFuture);
  }
}

class FakePermissions implements CallPermissions {
  FakePermissions([this.result = CallPermissionResult.granted]);

  CallPermissionResult result;
  final requested = <bool>[];
  int settingsOpened = 0;

  @override
  Future<CallPermissionResult> request({required bool video}) async {
    requested.add(video);
    return result;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

class FakeBackgroundService implements CallBackgroundService {
  /// The `video` argument of every start, in order.
  final starts = <bool>[];
  int stops = 0;

  @override
  Future<void> start({required bool video}) async => starts.add(video);

  @override
  Future<void> stop() async => stops++;
}

/// A service the platform refuses: both calls throw.
class ThrowingBackgroundService extends FakeBackgroundService {
  @override
  Future<void> start({required bool video}) async =>
      throw StateError('foreground service refused');

  @override
  Future<void> stop() async => throw StateError('stop failed');
}

/// Records what the call asks of the media engine. Its views are coloured
/// stand-ins keyed `local-view` and `remote-view`.
class FakeRtc implements RtcEngineGateway, RtcVideoViews {
  final _events = StreamController<RtcEvent>.broadcast();
  bool joined = false;
  bool left = false;
  bool released = false;
  bool? joinedVideo;
  String? joinedChannel;
  String? joinedToken;
  int? joinedUid;
  String? appId;
  bool? muted;
  bool? cameraOff;
  bool? speakerOn;
  int switches = 0;
  final renewedTokens = <String>[];

  @override
  Stream<RtcEvent> get events => _events.stream;

  void emit(RtcEvent event) => _events.add(event);

  @override
  Future<void> join({
    required String appId,
    required String token,
    required String channel,
    required int uid,
    required bool video,
  }) async {
    joined = true;
    this.appId = appId;
    joinedToken = token;
    joinedChannel = channel;
    joinedUid = uid;
    joinedVideo = video;
  }

  @override
  Future<void> setMuted(bool value) async => muted = value;

  @override
  Future<void> setCameraOff(bool value) async => cameraOff = value;

  @override
  Future<void> setSpeakerphone(bool value) async => speakerOn = value;

  @override
  Future<void> switchCamera() async => switches++;

  @override
  Future<void> renewToken(String token) async => renewedTokens.add(token);

  @override
  Future<void> leave() async => left = true;

  @override
  Future<void> release() async {
    released = true;
    if (!_events.isClosed) unawaited(_events.close());
  }

  @override
  Widget localView() =>
      const ColoredBox(key: ValueKey('local-view'), color: Colors.indigo);

  @override
  Widget remoteView({required int uid, required String channel}) =>
      const ColoredBox(key: ValueKey('remote-view'), color: Colors.teal);
}

/// An engine whose join fails.
class FailingJoinRtc extends FakeRtc {
  @override
  Future<void> join({
    required String appId,
    required String token,
    required String channel,
    required int uid,
    required bool video,
  }) async => throw StateError('join failed');
}
