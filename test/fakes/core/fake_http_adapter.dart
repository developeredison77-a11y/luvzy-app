import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:luvzy_app/core/api/api_support.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/config/app_env.dart';

import 'memory_token_store.dart';

/// One request as it reached the network.
class RecordedRequest {
  RecordedRequest({
    required this.method,
    required this.uri,
    required this.headers,
    required this.body,
    required this.form,
    required this.extra,
  });

  final String method;
  final Uri uri;

  /// Header names in lower case.
  final Map<String, String> headers;

  /// The raw body (JSON or url-encoded text), null when none was sent.
  final String? body;

  /// The multipart form, when one was sent.
  final FormData? form;
  final Map<String, Object?> extra;

  /// Path without the `/api/mobile/v1` prefix.
  String get path => uri.path.replaceFirst(ApiSupport.apiPrefix, '');

  Map<String, Object?> get json =>
      Map<String, Object?>.from(jsonDecode(body ?? '{}') as Map);

  Duration? get timeout => extra[DioApiClient.timeoutExtra] as Duration?;
}

/// A canned answer.
class FakeResponse {
  const FakeResponse(this.status, [this.body = '']);

  FakeResponse.json(this.status, Object? json) : body = jsonEncode(json);

  final int status;
  final String body;
}

typedef FakeHandler = FutureOr<FakeResponse> Function(RecordedRequest request);

/// Route-table [HttpClientAdapter]: keys are `METHOD /path` (API paths
/// without `/api/mobile/v1`; other URLs by their full path). Handlers may
/// throw (for example SocketException) to simulate transport failures.
class FakeHttpAdapter implements HttpClientAdapter {
  final requests = <RecordedRequest>[];
  final _routes = <String, FakeHandler>{};

  void on(String method, String path, FakeHandler handler) =>
      _routes['$method $path'] = handler;

  void reply(String method, String path, int status, [Object? json]) => on(
    method,
    path,
    (_) =>
        json == null ? FakeResponse(status) : FakeResponse.json(status, json),
  );

  Iterable<RecordedRequest> sent(String method, String path) =>
      requests.where((r) => r.method == method && r.path == path);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = options.data;
    String? body;
    if (data is! FormData && requestStream != null) {
      final bytes = <int>[];
      await for (final chunk in requestStream) {
        bytes.addAll(chunk);
      }
      body = utf8.decode(bytes);
    } else if (requestStream != null) {
      // Multipart bodies are recorded as FormData, but the file streams must
      // still be read: an unread stream keeps the upload file open, and on
      // Windows the test's temp directory then cannot be deleted.
      await requestStream.drain<void>();
      // Like the real adapter, report the body as fully sent.
      final total = data.length;
      options.onSendProgress?.call(total, total);
    }
    final request = RecordedRequest(
      method: options.method,
      uri: options.uri,
      headers: {
        for (final entry in options.headers.entries)
          entry.key.toLowerCase(): '${entry.value}',
      },
      body: body,
      form: data is FormData ? data : null,
      extra: Map.of(options.extra),
    );
    requests.add(request);
    final handler = _routes['${request.method} ${request.path}'];
    if (handler == null) {
      throw StateError('No fake route for ${request.method} ${request.path}');
    }
    final response = await handler(request);
    return ResponseBody.fromString(
      response.body,
      response.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const testApiBase = 'https://api.test';

/// A [DioApiClient] on [testApiBase] over [adapter].
DioApiClient testClient(
  FakeHttpAdapter adapter, {
  MemoryTokenStore? tokens,
  Duration timeout = DioApiClient.defaultTimeout,
  bool requireHttps = false,
  AppEnv env = const AppEnv(apiBaseUrl: testApiBase),
}) => DioApiClient(
  tokenStore: tokens ?? MemoryTokenStore('test-token'),
  env: env,
  adapter: adapter,
  timeout: timeout,
  requireHttps: requireHttps,
);
