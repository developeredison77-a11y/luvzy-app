import 'package:equatable/equatable.dart';

/// Why an operation failed. Pages turn it into text with
/// `l10n.failureMessage(failure)`; blocs and data layers never produce text.
enum FailureKind {
  network,
  timeout,
  tls,
  insecureConnection,
  unauthenticated,
  forbidden,
  notFound,
  conflict,
  validation,
  rateLimited,
  unavailable,
  server,

  /// The server no longer accepts this app version (426).
  updateRequired,
  badResponse,

  /// Reading or writing on-device storage failed.
  storage,
  unknown,
}

/// A failed domain operation. Thrown by repositories and use cases, caught
/// by blocs and carried in their failure states.
class Failure extends Equatable implements Exception {
  const Failure(
    this.kind, {
    this.statusCode,
    this.code,
    this.reason,
    this.serverMessage,
    this.fieldErrors = const {},
    this.requiredCoins,
    this.balance,
    this.exhausted,
  });

  /// Any error as a failure: a [Failure] as is, anything else as
  /// [FailureKind.unknown].
  factory Failure.from(Object error) =>
      error is Failure ? error : const Failure(FailureKind.unknown);

  final FailureKind kind;
  final int? statusCode;

  /// The server's machine-readable `code`, for example `locale_not_available`.
  final String? code;

  /// The server's machine-readable 403 `reason`, for example
  /// `platform_disabled`.
  final String? reason;

  /// The server's own message, shown exactly as received when present.
  final String? serverMessage;
  final Map<String, List<String>> fieldErrors;
  final int? requiredCoins;
  final int? balance;

  /// Random match: true when every eligible host was already shown to the
  /// member (`no_hosts_available`).
  final bool? exhausted;

  /// True when no answer arrived (no connection, timeout or TLS failure).
  bool get isConnectionFailure =>
      kind == FailureKind.network ||
      kind == FailureKind.timeout ||
      kind == FailureKind.tls;

  /// The first server message for [field], if any.
  String? fieldError(String field) {
    final messages = fieldErrors[field];
    return messages == null || messages.isEmpty ? null : messages.first;
  }

  @override
  List<Object?> get props => [
    kind,
    statusCode,
    code,
    reason,
    serverMessage,
    fieldErrors,
    requiredCoins,
    balance,
    exhausted,
  ];
}
