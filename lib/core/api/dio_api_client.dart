import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_env.dart';
import '../storage/token_store.dart';
import 'api_exception.dart';
import 'api_logger.dart';
import 'api_support.dart';
import 'api_upload.dart';
import 'session_signal.dart';

/// Value of the `X-Client-Platform` header: `ios` on iOS, otherwise
/// `android`. Uses [defaultTargetPlatform] so tests never touch dart:io.
String clientPlatformName() =>
    defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

/// The one HTTP client for the LUVZY mobile API (`/api/mobile/v1`). Remote
/// data sources are its only callers.
///
/// - Answers are decoded here: a JSON object as is, other JSON as
///   `{'data': value}`, an empty body as `{}`; an unreadable 2xx is an error.
/// - Every call has a whole-request deadline ([timeout], 20 s by default).
/// - Authenticated calls without a stored token fail locally with
///   [ApiErrorKind.unauthenticated] and never reach the network.
/// - A 401 on an authenticated call clears the token once and reports
///   [SessionExpired] on [sessionSignals] (once until a new token is saved).
/// - A 403 with `verification_pending` / `host_terms_required` /
///   `account_deactivated` / `account_unverified` reports [AccessGated] and
///   keeps the token.
/// - A 403 with `terms_acceptance_required` reports
///   [TermsAcceptanceRequired].
/// - Nothing is retried automatically.
/// - Release builds refuse non-HTTPS addresses before any network access.
class DioApiClient {
  DioApiClient({
    required TokenStore tokenStore,
    required AppEnv env,
    HttpClientAdapter? adapter,
    bool requireHttps = kReleaseMode,
    this.timeout = defaultTimeout,
    ApiLogger? logger,
    String? appVersion,
  }) : _tokens = tokenStore,
       _appVersion = appVersion,
       _origin = env.apiBaseUrl,
       _requireHttps = requireHttps,
       _dio = Dio(
         BaseOptions(
           baseUrl: '${env.apiBaseUrl}${ApiSupport.apiPrefix}',
           responseType: ResponseType.plain,
           listFormat: ListFormat.multi,
           validateStatus: (_) => true,
           connectTimeout: timeout,
           headers: {Headers.acceptHeader: Headers.jsonContentType},
         ),
       ) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
    _dio.interceptors.addAll([
      InterceptorsWrapper(onRequest: _requireSecureConnection),
      InterceptorsWrapper(onRequest: _addClientHeaders),
      InterceptorsWrapper(onRequest: _attachToken),
      logger ?? ApiLogger(env.apiLogMode),
    ]);
  }

  static const defaultTimeout = Duration(seconds: 20);

  /// [RequestOptions.extra] keys.
  static const authExtra = 'luvzy_auth';
  static const timeoutExtra = 'luvzy_timeout';
  static const _sentTokenExtra = 'luvzy_sent_token';

  static const _maintenanceCode = 'app_maintenance';

  static const _jsonContentType = 'application/json; charset=utf-8';

  final TokenStore _tokens;
  final String _origin;
  final bool _requireHttps;
  final Dio _dio;

  /// Installed `versionName`, sent as `X-App-Version` (null: header omitted).
  final String? _appVersion;

  /// Default whole-request deadline.
  final Duration timeout;

  final _signals = StreamController<SessionSignal>.broadcast();
  final _appStatusHints = StreamController<void>.broadcast();

  /// True after [SessionExpired] was reported (or the token was cleared on
  /// purpose) until a new token is saved.
  bool _expiryReported = false;

  /// Set while [holdSessionEnd] runs: session ends are held back, not reported.
  bool _holdSessionEnd = false;
  SessionExpired? _heldExpiry;

  /// Session events for the auth module.
  Stream<SessionSignal> get sessionSignals => _signals.stream;

  /// Fires when an answer says the app status changed under the member: a
  /// 426 (version no longer accepted) or a 503 `app_maintenance`. Separate
  /// from [sessionSignals]; the app status gate refetches on it.
  Stream<void> get appStatusHints => _appStatusHints.stream;

  void dispose() {
    _signals.close();
    _appStatusHints.close();
    _dio.close(force: true);
  }

  // ---- Token ----

  Future<bool> hasToken() async {
    final token = await _tokens.read();
    return token != null && token.isNotEmpty;
  }

  /// Stores a newly issued token and re-arms the expiry report.
  Future<void> saveToken(String token) async {
    await _tokens.write(token);
    _expiryReported = false;
  }

  /// The server ended this session (a live `member.session.ended` push): clears
  /// the token and reports [SessionExpired] with the server's [code] and
  /// [message], once, exactly like a 401 would.
  Future<void> expireSession({String? code, String? message}) async {
    await _tokens.delete();
    if (_expiryReported) return;
    _report(SessionExpired(code: code, serverMessage: message));
  }

  /// Runs [action], a call that ends this device's own session on purpose
  /// (closing the account). The server also pushes a session end to this
  /// device, and that push can arrive before the answer; reporting it would
  /// sign the member out before the call finishes. Session ends seen meanwhile
  /// are held: dropped when [action] succeeds (it signs out itself), reported
  /// once when it fails.
  Future<T> holdSessionEnd<T>(Future<T> Function() action) async {
    _holdSessionEnd = true;
    _heldExpiry = null;
    try {
      final result = await action();
      _heldExpiry = null;
      return result;
    } finally {
      _holdSessionEnd = false;
      final held = _heldExpiry;
      _heldExpiry = null;
      if (held != null) _report(held);
    }
  }

  /// Reports [expiry] once, or holds it while [holdSessionEnd] runs.
  void _report(SessionExpired expiry) {
    if (_holdSessionEnd) {
      _heldExpiry ??= expiry;
      return;
    }
    if (_expiryReported) return;
    _expiryReported = true;
    _emit(expiry);
  }

  /// Forgets the token on purpose (sign out, closed account). No
  /// [SessionExpired] is reported for requests still in flight.
  Future<void> clearToken() async {
    _expiryReported = true;
    await _tokens.delete();
  }

  /// The bearer header, or empty when signed out.
  Future<Map<String, String>> authHeaders() async {
    final token = await _tokens.read();
    if (token == null || token.isEmpty) return const {};
    return {HttpHeaders.authorizationHeader: 'Bearer $token'};
  }

  /// Whether [url] is on this client's API origin (scheme, host and port).
  bool isApiUrl(String url) => ApiSupport.isSameOrigin(url, _origin);

  // ---- Requests ----

  Future<Map<String, Object?>> get(
    String path, {
    Map<String, Object?>? query,
    bool auth = true,
    Duration? timeout,
  }) => _request('GET', path, query: query, auth: auth, timeout: timeout);

  /// POST with a JSON body (`{}` when [body] is null).
  Future<Map<String, Object?>> post(
    String path, {
    Map<String, Object?>? body,
    bool auth = true,
    Duration? timeout,
  }) => _request(
    'POST',
    path,
    body: body ?? const {},
    auth: auth,
    timeout: timeout,
  );

  /// PUT with a JSON body (`{}` when [body] is null).
  Future<Map<String, Object?>> put(
    String path, {
    Map<String, Object?>? body,
    bool auth = true,
    Duration? timeout,
  }) => _request(
    'PUT',
    path,
    body: body ?? const {},
    auth: auth,
    timeout: timeout,
  );

  Future<Map<String, Object?>> patch(
    String path, {
    Map<String, Object?>? body,
    bool auth = true,
    Duration? timeout,
  }) => _request('PATCH', path, body: body, auth: auth, timeout: timeout);

  Future<Map<String, Object?>> delete(
    String path, {
    Map<String, Object?>? query,
    Map<String, Object?>? body,
    bool auth = true,
    Duration? timeout,
  }) => _request(
    'DELETE',
    path,
    query: query,
    body: body,
    auth: auth,
    timeout: timeout,
  );

  /// Authenticated `multipart/form-data` POST. Files are streamed with their
  /// length; [fields] are the text parts. Pass a longer [timeout] for video.
  /// [onSendProgress] reports the bytes sent so far and the total.
  Future<Map<String, Object?>> postMultipart(
    String path, {
    required List<ApiUpload> uploads,
    Map<String, String>? fields,
    Duration? timeout,
    void Function(int sent, int total)? onSendProgress,
  }) {
    final form = FormData(
      boundaryName: 'luvzy',
      camelCaseContentDisposition: true,
    );
    fields?.forEach((key, value) => form.fields.add(MapEntry(key, value)));
    for (final upload in uploads) {
      form.files.add(
        MapEntry(
          upload.field,
          MultipartFile.fromStream(
            upload.open,
            upload.length,
            filename: upload.safeFilename,
            contentType: DioMediaType.parse(upload.contentType),
          ),
        ),
      );
    }
    return _request(
      'POST',
      path,
      form: form,
      auth: true,
      timeout: timeout,
      onSendProgress: onSendProgress,
    );
  }

  /// Authenticated `application/x-www-form-urlencoded` POST to an absolute
  /// [url] on the API origin (Laravel broadcasting auth).
  Future<Map<String, Object?>> postForm(
    String url,
    Map<String, String> fields, {
    Duration? timeout,
  }) => _request('POST', url, urlEncoded: fields, auth: true, timeout: timeout);

  Future<Map<String, Object?>> _request(
    String method,
    String path, {
    Map<String, Object?>? query,
    Map<String, Object?>? body,
    FormData? form,
    Map<String, String>? urlEncoded,
    required bool auth,
    Duration? timeout,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    final deadline = timeout ?? this.timeout;
    final cancel = CancelToken();
    final Object? data = form ?? urlEncoded ?? _jsonBody(body);
    final Response<String> response;
    try {
      response = await _dio
          .request<String>(
            path,
            data: data,
            queryParameters: _queryParameters(query),
            cancelToken: cancel,
            onSendProgress: onSendProgress,
            options: Options(
              method: method,
              contentType: urlEncoded != null
                  ? Headers.formUrlEncodedContentType
                  : body != null
                  ? _jsonContentType
                  : null,
              extra: {authExtra: auth, timeoutExtra: deadline},
            ),
          )
          .timeout(
            deadline,
            onTimeout: () {
              cancel.cancel();
              throw const ApiException(ApiErrorKind.timeout);
            },
          );
    } on DioException catch (error) {
      throw _fromDio(error);
    } on TimeoutException {
      throw const ApiException(ApiErrorKind.timeout);
    }
    return _decode(response, auth: auth);
  }

  static String? _jsonBody(Map<String, Object?>? body) =>
      body == null ? null : jsonEncode(body);

  /// Null values are dropped, lists repeat their key, everything else is
  /// sent as text.
  static Map<String, Object>? _queryParameters(Map<String, Object?>? query) {
    if (query == null || query.isEmpty) return null;
    return {
      for (final entry in query.entries)
        if (entry.value is Iterable)
          entry.key: [
            for (final item in entry.value! as Iterable)
              if (item != null) '$item',
          ]
        else if (entry.value != null)
          entry.key: '${entry.value}',
    };
  }

  // ---- Interceptors ----

  void _requireSecureConnection(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    if (_requireHttps && options.uri.scheme != 'https') {
      handler.reject(
        DioException(
          requestOptions: options,
          error: const ApiException(ApiErrorKind.insecureConnection),
        ),
      );
      return;
    }
    handler.next(options);
  }

  void _addClientHeaders(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    options.headers['X-Client-Platform'] = clientPlatformName();
    final version = _appVersion;
    if (version != null && version.isNotEmpty) {
      options.headers['X-App-Version'] = version;
    }
    if (options.data == null) {
      options.headers.remove(Headers.contentTypeHeader);
      options.contentType = null;
    }
    handler.next(options);
  }

  Future<void> _attachToken(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[authExtra] != true) {
      handler.next(options);
      return;
    }
    final token = await _tokens.read();
    if (token == null || token.isEmpty) {
      handler.reject(
        DioException(
          requestOptions: options,
          error: const ApiException(
            ApiErrorKind.unauthenticated,
            statusCode: 401,
            data: {'code': ApiException.tokenMissingCode},
          ),
        ),
      );
      return;
    }
    options.headers[HttpHeaders.authorizationHeader] = 'Bearer $token';
    options.extra[_sentTokenExtra] = token;
    handler.next(options);
  }

  // ---- Responses ----

  Future<Map<String, Object?>> _decode(
    Response<String> response, {
    required bool auth,
  }) async {
    final status = response.statusCode ?? 0;
    final ok = status >= 200 && status < 300;
    Object? payload;
    final text = (response.data ?? '').trim();
    if (text.isNotEmpty) {
      try {
        payload = jsonDecode(text);
      } on FormatException {
        if (ok) {
          throw ApiException(ApiErrorKind.badResponse, statusCode: status);
        }
      }
    }
    final result = payload is Map
        ? Map<String, Object?>.from(payload)
        : payload == null
        ? <String, Object?>{}
        : <String, Object?>{'data': payload};
    if (ok) return result;

    final message = result['message']?.toString().trim() ?? '';
    final serverMessage = message.isEmpty ? null : message;
    final rawCode = result['code'];
    final code = rawCode is String && rawCode.isNotEmpty ? rawCode : null;
    if (status == 401 && auth) {
      final sent = response.requestOptions.extra[_sentTokenExtra];
      await _expire(sent is String ? sent : null, code, serverMessage);
    } else if (status == 403 &&
        code != null &&
        AccessGated.codes.contains(code)) {
      _emit(AccessGated(code: code, serverMessage: serverMessage));
    } else if (status == 403 && code == TermsAcceptanceRequired.codeName) {
      _emit(TermsAcceptanceRequired(serverMessage: serverMessage));
    } else if (status == 426 || (status == 503 && code == _maintenanceCode)) {
      // The status read itself never hints (it would refetch forever).
      final own = response.requestOptions.path == ApiSupport.appStatus;
      if (!own && !_appStatusHints.isClosed) _appStatusHints.add(null);
    }
    throw ApiException(
      ApiException.kindForStatus(status),
      statusCode: status,
      serverMessage: serverMessage,
      fieldErrors: _fieldErrors(result['errors']),
      data: result,
    );
  }

  /// Clears the token that was rejected (never a newer one saved meanwhile)
  /// and reports the expiry once.
  Future<void> _expire(String? sent, String? code, String? message) async {
    final current = await _tokens.read();
    if (current != null && current.isNotEmpty && current != sent) return;
    if (current != null) await _tokens.delete();
    if (_expiryReported) return;
    _report(SessionExpired(code: code, serverMessage: message));
  }

  void _emit(SessionSignal signal) {
    if (!_signals.isClosed) _signals.add(signal);
  }

  static Map<String, List<String>> _fieldErrors(Object? raw) {
    final errors = <String, List<String>>{};
    if (raw is! Map) return errors;
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is List) {
        errors['${entry.key}'] = [for (final item in value) '$item'];
      } else if (value is String) {
        errors['${entry.key}'] = [value];
      }
    }
    return errors;
  }

  static ApiException _fromDio(DioException error) {
    final cause = error.error;
    if (cause is ApiException) return cause;
    if (cause is TimeoutException) {
      return const ApiException(ApiErrorKind.timeout);
    }
    if (cause is TlsException || cause is HandshakeException) {
      return const ApiException(ApiErrorKind.tls);
    }
    if (cause is SocketException) {
      return const ApiException(ApiErrorKind.network);
    }
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.transformTimeout ||
      DioExceptionType.cancel => const ApiException(ApiErrorKind.timeout),
      DioExceptionType.badCertificate => const ApiException(ApiErrorKind.tls),
      DioExceptionType.connectionError => const ApiException(
        ApiErrorKind.network,
      ),
      DioExceptionType.badResponse ||
      DioExceptionType.unknown => const ApiException(ApiErrorKind.unknown),
    };
  }
}
