import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/calls/data/call_background_service.dart';
import 'package:luvzy_app/features/calls/data/call_permissions.dart';
import 'package:luvzy_app/features/calls/data/rtc_engine_gateway.dart';
import 'package:luvzy_app/features/profile/domain/entities/demo_state.dart';
import 'package:luvzy_app/features/profile/domain/repositories/demo_repository.dart';
import 'package:luvzy_app/features/session/session_controller.dart';
import 'package:luvzy_app/features/wallet/data/alternative_billing.dart';
import 'package:luvzy_app/features/wallet/data/razorpay_gateway.dart';
import 'package:luvzy_app/features/wallet/data/wallet_models.dart';

ApiResponse jsonResponse(int status, Object? body) =>
    ApiResponse(status, jsonEncode(body));

typedef RouteHandler = ApiResponse Function(ApiRequest request);

/// Route-table transport. Keys are `METHOD /path` (without [apiPathPrefix]).
class FakeTransport implements ApiTransport {
  final requests = <ApiRequest>[];
  final _routes = <String, RouteHandler>{};

  void on(String method, String path, RouteHandler handler) =>
      _routes['$method $path'] = handler;

  void reply(String method, String path, int status, Object? body) =>
      on(method, path, (_) => jsonResponse(status, body));

  Iterable<ApiRequest> sent(String method, String path) => requests.where(
    (r) => r.method == method && r.uri.path == '$apiPathPrefix$path',
  );

  Map<String, Object?> bodyOf(ApiRequest request) =>
      Map<String, Object?>.from(jsonDecode(request.body ?? '{}') as Map);

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    requests.add(request);
    final path = request.uri.path.replaceFirst(apiPathPrefix, '');
    final handler = _routes['${request.method} $path'];
    if (handler == null) {
      throw StateError('No fake route for ${request.method} $path');
    }
    return handler(request);
  }
}

/// A [FakeTransport] that holds back the response for chosen paths until the
/// matching gate completes, to exercise in-flight request races.
class GatedTransport extends FakeTransport {
  final gates = <String, Completer<void>>{};

  /// Every request path that reached the transport, including held ones.
  final started = <String>[];

  /// Holds responses for [path] (without [apiPathPrefix]) until [release].
  void hold(String path) => gates[path] = Completer<void>();
  void release(String path) => gates[path]?.complete();

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    final path = request.uri.path.replaceFirst(apiPathPrefix, '');
    started.add(path);
    final gate = gates[path];
    if (gate != null) await gate.future;
    return super.send(request);
  }
}

class MemoryTokenStore implements ApiTokenStore {
  MemoryTokenStore([this.token]);
  String? token;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String value) async => token = value;
  @override
  Future<void> delete() async => token = null;
}

class MemoryDemoRepository implements DemoRepository {
  DemoState? data;
  @override
  Future<void> clear() async => data = null;
  @override
  Future<DemoState?> load() async => data;
  @override
  Future<void> save(DemoState value) async => data = value;
}

CustomerApi testApi(FakeTransport transport, {MemoryTokenStore? tokens}) =>
    CustomerApi(
      tokenStore: tokens ?? MemoryTokenStore('test-token'),
      transport: transport,
      baseUrl: 'https://api.test',
    );

/// A session that is already signed in (skips the network bootstrap).
class FixedSession extends SessionController {
  FixedSession({this.profileType = 'boy'});
  final String profileType;
  @override
  SessionState build() => SessionState(
    SessionStatus.authenticated,
    SessionUser(id: 1, name: 'Test', profileType: profileType),
  );
}

class FakeAlternativeBilling implements AlternativeBillingChoice {
  FakeAlternativeBilling([
    this.result = const AlternativeBillingChosen('ext-token-1'),
  ]);
  AlternativeBillingResult result;
  final asked = <CoinPackage>[];
  @override
  Future<AlternativeBillingResult> chooseBilling(CoinPackage pack) async {
    asked.add(pack);
    return result;
  }
}

class FakeRazorpay implements RazorpayGateway {
  final _events = StreamController<RazorpayEvent>.broadcast();
  final opened = <Map<String, Object?>>[];
  @override
  Stream<RazorpayEvent> get events => _events.stream;
  @override
  void open(Map<String, Object?> options) => opened.add(options);
  void emit(RazorpayEvent event) => _events.add(event);
  @override
  void dispose() => _events.close();
}

class FakePermissions implements CallPermissions {
  FakePermissions([this.result = CallPermissionResult.granted]);
  CallPermissionResult result;
  final requested = <bool>[];
  @override
  Future<CallPermissionResult> request({required bool video}) async {
    requested.add(video);
    return result;
  }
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

class FakeRtc implements RtcEngineGateway {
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
  Widget localView() => const SizedBox.shrink();
  @override
  Widget remoteView({required int uid, required String channel}) =>
      const SizedBox.shrink();
}
