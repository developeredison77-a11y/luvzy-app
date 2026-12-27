import 'app_text.dart';
import '../api/api_exception.dart';
import '../errors/call_lock_codes.dart';
import '../errors/failure.dart';

extension FailureMessages on AppText {
  /// Text for [failure]: the server's own message exactly as received when
  /// it sent one, otherwise a localized message for its kind.
  String failureMessage(Failure failure) {
    if (failure.code == CallLockCodes.presenceLockedInCall) {
      return presenceLockedInCallToast;
    }
    if (failure.code == CallLockCodes.signOutInCall) return signOutInCallToast;
    final server = failure.serverMessage?.trim();
    if (server != null && server.isNotEmpty) return server;
    if (failure.code == 'stale_settings') return settingsToastStale;
    if (failure.code == 'ring_device_required') {
      return ringDeviceRequiredMessage(failure.reason);
    }
    return switch (failure.kind) {
      FailureKind.network => errorsNetwork,
      FailureKind.timeout => errorsTimeout,
      FailureKind.tls => errorsTls,
      FailureKind.insecureConnection => errorsInsecureConnection,
      FailureKind.unauthenticated =>
        failure.code == ApiException.tokenMissingCode
            ? errorsSignInRequired
            : errorsSessionExpired,
      FailureKind.forbidden => errorsForbidden,
      FailureKind.notFound => errorsNotFound,
      FailureKind.conflict => errorsConflict,
      FailureKind.validation => errorsValidation,
      FailureKind.rateLimited => errorsRateLimited,
      FailureKind.unavailable => errorsUnavailable,
      FailureKind.server => errorsServer,
      FailureKind.updateRequired => errorsUpdateRequired,
      FailureKind.badResponse => errorsBadResponse,
      FailureKind.storage => errorsGenericTryAgain,
      FailureKind.unknown => errorsUnknown,
    };
  }

  /// Why a girl cannot go online yet, from the server's 409 `reason`.
  String ringDeviceRequiredMessage(String? reason) => switch (reason) {
    'notifications_denied' => presenceRingDeviceRequiredNotifications,
    'call_alerts_blocked' => presenceRingDeviceRequiredChannel,
    _ => presenceRingDeviceRequiredNoDevice,
  };
}
