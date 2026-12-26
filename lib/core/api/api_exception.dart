import '../errors/failure.dart';

/// Why an API call failed. Never carries display text: pages map it (or the
/// server's own message) to localized copy.
enum ApiErrorKind {
  /// No connection or the host could not be reached.
  network,

  /// No complete answer within the request deadline.
  timeout,

  /// The secure connection could not be established.
  tls,

  /// A release build was configured with a non-HTTPS API address.
  insecureConnection,

  /// 401, or an authenticated call without a stored token.
  unauthenticated,
  forbidden,
  notFound,
  conflict,
  validation,
  rateLimited,

  /// 502, 503 or 504.
  unavailable,

  /// Other 5xx.
  server,

  /// 426: this app version is no longer accepted by the server.
  updateRequired,

  /// A 2xx answer that could not be read.
  badResponse,
  unknown,
}

/// A failed API call as [DioApiClient] reports it to data sources.
class ApiException implements Exception {
  const ApiException(
    this.kind, {
    this.statusCode,
    this.serverMessage,
    this.fieldErrors = const {},
    this.data = const {},
  });

  /// [code] of the local "no token stored" refusal (no request was sent).
  static const tokenMissingCode = 'token_missing';

  /// Kind for an HTTP error [status].
  static ApiErrorKind kindForStatus(int status) => switch (status) {
    401 => ApiErrorKind.unauthenticated,
    403 => ApiErrorKind.forbidden,
    404 => ApiErrorKind.notFound,
    409 => ApiErrorKind.conflict,
    422 => ApiErrorKind.validation,
    426 => ApiErrorKind.updateRequired,
    429 => ApiErrorKind.rateLimited,
    502 || 503 || 504 => ApiErrorKind.unavailable,
    >= 500 => ApiErrorKind.server,
    _ => ApiErrorKind.unknown,
  };

  final ApiErrorKind kind;

  /// HTTP status, or null when no answer arrived.
  final int? statusCode;

  /// The server's `message`, exactly as received (already localized by the
  /// backend). Null when the body had none.
  final String? serverMessage;

  /// Laravel validation errors per field, as received.
  final Map<String, List<String>> fieldErrors;

  /// The full decoded error body (or a local marker such as
  /// [tokenMissingCode] under `code`).
  final Map<String, Object?> data;

  /// Machine-readable `code` of the error body, if any.
  String? get code => _nonEmptyString(data['code']);

  /// Machine-readable `reason` of a 403, such as `platform_disabled`.
  String? get reason => _nonEmptyString(data['reason']);
  int? get requiredCoins => _asInt(data['required_coins']);
  int? get balance => _asInt(data['balance']);
  bool? get exhausted =>
      data['exhausted'] is bool ? data['exhausted'] as bool : null;

  /// True when the request never got an answer (no connection, timeout, TLS).
  bool get isConnectionFailure => statusCode == null && !_local;

  bool get _local =>
      kind == ApiErrorKind.insecureConnection || code == tokenMissingCode;

  /// The domain-facing failure for this exception.
  Failure toFailure() => Failure(
    switch (kind) {
      ApiErrorKind.network => FailureKind.network,
      ApiErrorKind.timeout => FailureKind.timeout,
      ApiErrorKind.tls => FailureKind.tls,
      ApiErrorKind.insecureConnection => FailureKind.insecureConnection,
      ApiErrorKind.unauthenticated => FailureKind.unauthenticated,
      ApiErrorKind.forbidden => FailureKind.forbidden,
      ApiErrorKind.notFound => FailureKind.notFound,
      ApiErrorKind.conflict => FailureKind.conflict,
      ApiErrorKind.validation => FailureKind.validation,
      ApiErrorKind.rateLimited => FailureKind.rateLimited,
      ApiErrorKind.unavailable => FailureKind.unavailable,
      ApiErrorKind.server => FailureKind.server,
      ApiErrorKind.updateRequired => FailureKind.updateRequired,
      ApiErrorKind.badResponse => FailureKind.badResponse,
      ApiErrorKind.unknown => FailureKind.unknown,
    },
    statusCode: statusCode,
    code: code,
    reason: reason,
    serverMessage: serverMessage,
    fieldErrors: fieldErrors,
    requiredCoins: requiredCoins,
    balance: balance,
    exhausted: exhausted,
  );

  static String? _nonEmptyString(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  static int? _asInt(Object? value) => value is num ? value.toInt() : null;

  @override
  String toString() => 'ApiException($kind, status: $statusCode, code: $code)';
}

/// Runs [call] and turns an [ApiException] into its [Failure]. Repository
/// implementations wrap their data-source calls with it, so domain and
/// presentation only ever see [Failure].
Future<T> guardApi<T>(Future<T> Function() call) async {
  try {
    return await call();
  } on ApiException catch (error) {
    throw error.toFailure();
  }
}
