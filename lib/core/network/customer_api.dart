import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const _apiBase = String.fromEnvironment(
  'LUVZY_API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8002',
);

/// Versioned mobile API surface on the Laravel backend (`routes/api/mobile.php`).
/// Same member routes and rules as the website's `/api/v1`; sign-in is
/// `/auth/*`. Server-generated media URLs may still point at `/api/v1/...`;
/// [CustomerApi.resolveUrl] re-roots any `/api/` URL on the configured host.
const apiPathPrefix = '/api/mobile/v1';

const apiRequestTimeout = Duration(seconds: 20);

/// Value of the `X-Client-Platform` header: `ios` on iOS, otherwise `android`.
/// Uses [defaultTargetPlatform] so tests and web builds never touch dart:io.
String clientPlatformName() =>
    defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

final apiTokenStoreProvider = Provider<ApiTokenStore>(
  (ref) => SecureApiTokenStore(),
);
final customerApiProvider = Provider<CustomerApi>((ref) {
  final api = CustomerApi(tokenStore: ref.watch(apiTokenStoreProvider));
  ref.onDispose(api.dispose);
  return api;
});
final notificationInboxProvider = FutureProvider<Map<String, Object?>>(
  (ref) => ref.read(customerApiProvider).inbox(),
);
final notificationPageProvider = FutureProvider.autoDispose
    .family<Map<String, Object?>, int>(
      (ref, page) => ref.read(customerApiProvider).inbox(page: page),
    );

final notificationCategoryPageProvider = FutureProvider.autoDispose
    .family<Map<String, Object?>, (String, int)>(
      (ref, selection) => ref
          .read(customerApiProvider)
          .inbox(category: selection.$1, page: selection.$2),
    );

/// Persists the bearer token. Abstracted so tests never touch the keychain.
abstract class ApiTokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

class SecureApiTokenStore implements ApiTokenStore {
  SecureApiTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'luvzy_customer_api_token';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _tokenKey);
  @override
  Future<void> write(String token) =>
      _storage.write(key: _tokenKey, value: token);
  @override
  Future<void> delete() => _storage.delete(key: _tokenKey);
}

/// One file part of a multipart request.
class ApiUpload {
  const ApiUpload({
    required this.field,
    required this.filename,
    required this.contentType,
    required this.length,
    required this.open,
  });

  /// In-memory upload (tests and small payloads).
  factory ApiUpload.bytes({
    required String field,
    required String filename,
    required String contentType,
    required List<int> bytes,
  }) => ApiUpload(
    field: field,
    filename: filename,
    contentType: contentType,
    length: bytes.length,
    open: () => Stream<List<int>>.value(bytes),
  );

  /// Streams a file from disk, so large videos are never held in memory.
  static Future<ApiUpload> file({
    required String field,
    required String path,
    String? filename,
  }) async {
    final file = File(path);
    final name = filename ?? path.split(Platform.pathSeparator).last;
    return ApiUpload(
      field: field,
      filename: name,
      contentType: mimeTypeFor(name),
      length: await file.length(),
      open: file.openRead,
    );
  }

  final String field;
  final String filename;
  final String contentType;
  final int length;
  final Stream<List<int>> Function() open;

  static String mimeTypeFor(String filename) {
    final dot = filename.lastIndexOf('.');
    final extension = dot < 0 ? '' : filename.substring(dot + 1).toLowerCase();
    return switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'mp4' => 'video/mp4',
      'webm' => 'video/webm',
      'mov' => 'video/quicktime',
      _ => 'application/octet-stream',
    };
  }
}

class ApiRequest {
  const ApiRequest({
    required this.method,
    required this.uri,
    required this.headers,
    this.body,
    this.fields,
    this.uploads,
    this.timeout = apiRequestTimeout,
  });
  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final String? body;

  /// Text parts of a multipart request (used together with [uploads]).
  final Map<String, String>? fields;

  /// File parts. When non-null the request is sent as multipart/form-data.
  final List<ApiUpload>? uploads;
  final Duration timeout;
}

class ApiResponse {
  const ApiResponse(this.statusCode, this.body, {this.headers = const {}});
  final int statusCode;
  final String body;

  /// Response headers with lower-case names (for example `etag`). Empty for
  /// transports that do not report them.
  final Map<String, String> headers;
}

/// Low-level HTTP transport. Implementations throw [SocketException],
/// [TimeoutException], [HttpException] or [TlsException] on transport
/// failures; [CustomerApi] converts them to [CustomerApiException].
abstract class ApiTransport {
  Future<ApiResponse> send(ApiRequest request);
}

class HttpClientTransport implements ApiTransport {
  const HttpClientTransport();

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    final client = HttpClient()..connectionTimeout = request.timeout;
    try {
      return await (() async {
        final call = await client.openUrl(request.method, request.uri);
        request.headers.forEach(call.headers.set);
        final uploads = request.uploads;
        if (uploads != null) {
          await _writeMultipart(call, request, uploads);
        } else {
          final body = request.body;
          if (body != null) call.add(utf8.encode(body));
        }
        final response = await call.close();
        final text = await response.transform(utf8.decoder).join();
        final headers = <String, String>{};
        response.headers.forEach(
          (name, values) => headers[name.toLowerCase()] = values.join(', '),
        );
        return ApiResponse(response.statusCode, text, headers: headers);
      })().timeout(request.timeout);
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> _writeMultipart(
    HttpClientRequest call,
    ApiRequest request,
    List<ApiUpload> uploads,
  ) async {
    final boundary = 'luvzy-${DateTime.now().microsecondsSinceEpoch}';
    String quote(String value) =>
        value.replaceAll('"', '').replaceAll(RegExp(r'[\r\n]'), ' ');
    final head = <List<int>>[];
    for (final entry in (request.fields ?? const <String, String>{}).entries) {
      head.add(
        utf8.encode(
          '--$boundary\r\nContent-Disposition: form-data; name="${quote(entry.key)}"\r\n\r\n${entry.value}\r\n',
        ),
      );
    }
    final fileHeads = [
      for (final upload in uploads)
        utf8.encode(
          '--$boundary\r\nContent-Disposition: form-data; name="${quote(upload.field)}"; filename="${quote(upload.filename)}"\r\nContent-Type: ${upload.contentType}\r\n\r\n',
        ),
    ];
    final tail = utf8.encode('--$boundary--\r\n');
    const crlf = [13, 10];
    var length = tail.length;
    for (final part in head) {
      length += part.length;
    }
    for (var i = 0; i < uploads.length; i++) {
      length += fileHeads[i].length + uploads[i].length + crlf.length;
    }
    call.headers.set(
      HttpHeaders.contentTypeHeader,
      'multipart/form-data; boundary=$boundary',
    );
    call.contentLength = length;
    head.forEach(call.add);
    for (var i = 0; i < uploads.length; i++) {
      call.add(fileHeads[i]);
      await call.addStream(uploads[i].open());
      call.add(crlf);
    }
    call.add(tail);
  }
}

class CustomerApi {
  CustomerApi({
    ApiTokenStore? tokenStore,
    ApiTransport? transport,
    String? baseUrl,
    this.timeout = apiRequestTimeout,
  }) : _tokenStore = tokenStore ?? SecureApiTokenStore(),
       _transport = transport ?? const HttpClientTransport(),
       _baseUrl = (baseUrl ?? _apiBase).replaceAll(RegExp(r'/+$'), '');

  final ApiTokenStore _tokenStore;
  final ApiTransport _transport;
  final String _baseUrl;
  final Duration timeout;
  final _unauthorized = StreamController<ApiUnauthorized>.broadcast();

  /// Emits when an authenticated request was rejected with 401. The token has
  /// already been cleared when this fires. The event carries the server's
  /// message (for example "Your account is not active.") and `code`, either of
  /// which is null when the body had none.
  Stream<ApiUnauthorized> get unauthorized => _unauthorized.stream;

  void dispose() => _unauthorized.close();

  Future<bool> hasToken() async {
    final token = await _tokenStore.read();
    return token != null && token.isNotEmpty;
  }

  Future<void> clearSession() => _tokenStore.delete();

  Future<Map<String, String>> authHeaders() async {
    final token = await _tokenStore.read();
    if (token == null || token.isEmpty) return const {};
    return {HttpHeaders.authorizationHeader: 'Bearer $token'};
  }

  /// Whether [url] points at the configured API origin (scheme, host and
  /// port). Only such URLs may receive the bearer token.
  bool isApiUrl(String url) {
    final parsed = Uri.tryParse(url);
    final base = Uri.tryParse(_baseUrl);
    if (parsed == null || base == null || !parsed.hasAuthority) return false;
    return parsed.scheme == base.scheme &&
        parsed.host == base.host &&
        parsed.port == base.port;
  }

  /// The single place that decides whether an image or video request carries
  /// credentials: [headers] (from [authHeaders]) are returned only for URLs on
  /// the API origin, so the token is never sent to a third-party host.
  Map<String, String> authHeadersFor(String url, Map<String, String> headers) =>
      isApiUrl(url) ? headers : const {};

  /// Photo URLs are generated by the backend with its own APP_URL, which is
  /// not always reachable from the device. Re-root API URLs on the configured
  /// base so authenticated image requests reach the same host as the API.
  String resolveUrl(String url) {
    final parsed = Uri.tryParse(url);
    final base = Uri.tryParse(_baseUrl);
    if (parsed == null || base == null || !parsed.path.startsWith('/api/')) {
      return url;
    }
    return parsed
        .replace(scheme: base.scheme, host: base.host, port: base.port)
        .toString();
  }

  Future<Map<String, Object?>> get(
    String path, {
    Map<String, Object?>? query,
    bool withAuth = true,
  }) => _request('GET', path, query: query, withAuth: withAuth);

  Future<Map<String, Object?>> post(
    String path, {
    Map<String, Object?>? body,
    bool withAuth = true,
  }) => _request('POST', path, body: body ?? const {}, withAuth: withAuth);

  Future<Map<String, Object?>> patch(
    String path, {
    Map<String, Object?>? body,
    bool withAuth = true,
  }) => _request('PATCH', path, body: body, withAuth: withAuth);

  Future<Map<String, Object?>> put(
    String path, {
    Map<String, Object?>? body,
    bool withAuth = true,
  }) => _request('PUT', path, body: body ?? const {}, withAuth: withAuth);

  Future<Map<String, Object?>> delete(
    String path, {
    Map<String, Object?>? query,
    bool withAuth = true,
  }) => _request('DELETE', path, query: query, withAuth: withAuth);

  /// `multipart/form-data` upload ([fields] are the text parts).
  Future<Map<String, Object?>> postMultipart(
    String path, {
    required List<ApiUpload> uploads,
    Map<String, String>? fields,
    Duration? timeout,
  }) => _request(
    'POST',
    path,
    uploads: uploads,
    fields: fields,
    timeout: timeout,
  );

  Future<Map<String, Object?>> requestLoginOtp({required String phone}) async =>
      post('/auth/otp/request', body: {'phone': phone}, withAuth: false);

  Future<Map<String, Object?>> loginWithOtp({
    required String phone,
    required String challengeId,
    required String otp,
  }) => _authenticate('/auth/otp/verify', {
    'phone': phone,
    'challenge_id': challengeId,
    'otp': otp,
  });

  Future<Map<String, Object?>> requestPhoneLinkOtp({
    required String email,
    required String password,
    required String phone,
  }) async => post(
    '/auth/phone/link/request',
    body: {'email': email, 'password': password, 'phone': phone},
    withAuth: false,
  );

  Future<Map<String, Object?>> linkPhoneWithOtp({
    required String phone,
    required String challengeId,
    required String otp,
  }) => _authenticate('/auth/phone/link/verify', {
    'phone': phone,
    'challenge_id': challengeId,
    'otp': otp,
  });

  Future<Map<String, Object?>> register(Map<String, Object?> data) =>
      _authenticate('/auth/register', data);

  /// Current account for the stored token (`GET /auth/me`).
  Future<Map<String, Object?>> me() async {
    final response = await get('/auth/me');
    final user = response['user'];
    if (user is! Map) {
      throw const CustomerApiException(
        'The LUVZY service returned an unreadable response.',
      );
    }
    return Map<String, Object?>.from(user);
  }

  Future<Map<String, Object?>> _authenticate(
    String path,
    Map<String, Object?> data,
  ) async {
    final response = await post(path, body: data, withAuth: false);
    if (response['registration_required'] == true) return response;
    final token = response['token'] as String?;
    if (token == null || token.isEmpty) {
      throw const CustomerApiException(
        'The account service did not issue a mobile session token.',
      );
    }
    await _tokenStore.write(token);
    return Map<String, Object?>.from(response['user'] as Map);
  }

  Future<Map<String, Object?>> inbox({int? page, String? category}) => get(
    '/notifications',
    query: {
      if (page != null) 'page': page,
      if (category != null && category != 'all') 'category': category,
    },
  );

  Future<void> markRead(int id) async => patch('/notifications/$id/read');

  Future<void> markAllRead() async => patch('/notifications/read-all');

  Future<void> setNotificationsEnabled(bool enabled) async => patch(
    '/notification-preferences',
    body: {'notifications_enabled': enabled},
  );

  Future<void> logout() async {
    try {
      await post('/auth/logout');
    } finally {
      await _tokenStore.delete();
    }
  }

  Future<Map<String, Object?>> _request(
    String method,
    String path, {
    Map<String, Object?>? body,
    Map<String, Object?>? query,
    List<ApiUpload>? uploads,
    Map<String, String>? fields,
    Duration? timeout,
    bool withAuth = true,
  }) async {
    final response = await _send(
      method,
      path,
      body: body,
      query: query,
      uploads: uploads,
      fields: fields,
      timeout: timeout,
      withAuth: withAuth,
    );
    return _decode(response, withAuth: withAuth);
  }

  /// Builds and sends one request and maps transport failures to
  /// [CustomerApiException].
  Future<ApiResponse> _send(
    String method,
    String path, {
    Map<String, Object?>? body,
    Map<String, Object?>? query,
    List<ApiUpload>? uploads,
    Map<String, String>? fields,
    Duration? timeout,
    bool withAuth = true,
  }) async {
    if (kReleaseMode && !_baseUrl.startsWith('https://')) {
      throw const CustomerApiException(
        'A secure (HTTPS) connection to LUVZY is required.',
      );
    }
    final headers = <String, String>{
      HttpHeaders.acceptHeader: 'application/json',
      'X-Client-Platform': clientPlatformName(),
    };
    if (body != null) {
      headers[HttpHeaders.contentTypeHeader] =
          'application/json; charset=utf-8';
    }
    if (withAuth) {
      final token = await _tokenStore.read();
      if (token == null || token.isEmpty) {
        throw const CustomerApiException(
          'Sign in to continue.',
          statusCode: 401,
        );
      }
      headers[HttpHeaders.authorizationHeader] = 'Bearer $token';
    }
    var uri = Uri.parse('$_baseUrl$apiPathPrefix$path');
    if (query != null && query.isNotEmpty) {
      uri = uri.replace(
        queryParameters: {
          for (final entry in query.entries)
            if (entry.value is Iterable)
              entry.key: [for (final item in entry.value! as Iterable) '$item']
            else if (entry.value != null)
              entry.key: '${entry.value}',
        },
      );
    }
    try {
      return await _transport.send(
        ApiRequest(
          method: method,
          uri: uri,
          headers: headers,
          body: body == null ? null : jsonEncode(body),
          fields: fields,
          uploads: uploads,
          timeout: timeout ?? this.timeout,
        ),
      );
    } on TimeoutException {
      throw const CustomerApiException(
        'LUVZY is taking too long to respond. Check your connection and try again.',
      );
    } on SocketException {
      throw const CustomerApiException(
        'Could not reach LUVZY. Check the API address and connection.',
      );
    } on TlsException {
      throw const CustomerApiException(
        'A secure connection to LUVZY could not be established.',
      );
    } on HttpException {
      throw const CustomerApiException(
        'The LUVZY service could not complete this request.',
      );
    }
  }

  Future<Map<String, Object?>> _decode(
    ApiResponse response, {
    required bool withAuth,
  }) async {
    final status = response.statusCode;
    final ok = status >= 200 && status < 300;
    Object? payload;
    final text = response.body.trim();
    if (text.isNotEmpty) {
      try {
        payload = jsonDecode(text);
      } on FormatException {
        if (ok) {
          throw const CustomerApiException(
            'The LUVZY service returned an unreadable response.',
          );
        }
      }
    }
    final result = payload is Map
        ? Map<String, Object?>.from(payload)
        : payload == null
        ? <String, Object?>{}
        : <String, Object?>{'data': payload};
    if (ok) return result;

    final serverMessage = result['message']?.toString().trim() ?? '';
    if (status == 401 && withAuth) {
      await _tokenStore.delete();
      if (!_unauthorized.isClosed) {
        final code = result['code'];
        _unauthorized.add(
          ApiUnauthorized(
            message: serverMessage.isEmpty ? null : serverMessage,
            code: code is String && code.isNotEmpty ? code : null,
          ),
        );
      }
    }
    final fieldErrors = <String, List<String>>{};
    final rawErrors = result['errors'];
    if (rawErrors is Map) {
      for (final entry in rawErrors.entries) {
        final value = entry.value;
        if (value is List) {
          fieldErrors[entry.key.toString()] = value
              .map((item) => item.toString())
              .toList(growable: false);
        } else if (value is String) {
          fieldErrors[entry.key.toString()] = [value];
        }
      }
    }
    throw CustomerApiException(
      serverMessage.isNotEmpty ? serverMessage : _defaultMessage(status),
      fieldErrors: fieldErrors,
      fromApi: true,
      statusCode: status,
      data: result,
    );
  }

  static String _defaultMessage(int status) => switch (status) {
    401 => 'Your session has expired. Sign in again.',
    403 => 'You are not allowed to do that.',
    404 => 'That could not be found.',
    409 => 'That is not available right now.',
    422 => 'Some details need to be corrected.',
    429 => 'Too many attempts. Please wait a moment and try again.',
    502 || 503 || 504 => 'This feature is temporarily unavailable.',
    >= 500 => 'The LUVZY service ran into a problem. Please try again.',
    _ => 'The LUVZY service could not complete this request.',
  };
}

/// A 401 on an authenticated request.
class ApiUnauthorized {
  const ApiUnauthorized({this.message, this.code});
  final String? message;
  final String? code;
}

class CustomerApiException implements Exception {
  const CustomerApiException(
    this.message, {
    this.fieldErrors = const {},
    this.fromApi = false,
    this.statusCode,
    this.data = const {},
  });
  final String message;
  final Map<String, List<String>> fieldErrors;
  final bool fromApi;
  final int? statusCode;

  /// Full decoded error body, so callers can read extras such as
  /// `required_coins` and `balance`.
  final Map<String, Object?> data;

  /// The machine-readable `code` of the error body (for example
  /// `locale_not_available`), or null when the server sent none. Prefer it over
  /// matching `message`, which is localized.
  String? get code {
    final value = data['code'];
    return value is String && value.isNotEmpty ? value : null;
  }

  /// True when the request never got an answer (no connection, timeout, TLS).
  bool get isConnectionFailure => !fromApi && statusCode == null;

  bool get isUnauthorized => statusCode == 401;
  bool get isUnavailable => statusCode == 503;

  /// The server refused the request for this platform (for example coin
  /// purchases that are disabled in the app). See [reason].
  bool get isForbidden => statusCode == 403;

  /// The machine-readable `reason` of a 403, such as `platform_disabled`.
  String? get reason {
    final value = data['reason'];
    return value is String && value.isNotEmpty ? value : null;
  }

  bool get isConflict => statusCode == 409;
  int? get requiredCoins => _asInt(data['required_coins']);
  int? get balance => _asInt(data['balance']);

  static int? _asInt(Object? value) => value is num ? value.toInt() : null;

  @override
  String toString() => message;
}
