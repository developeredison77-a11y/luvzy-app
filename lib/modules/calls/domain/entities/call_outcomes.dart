/// Why a call ended, for a one-time message on the previous screen. Null on
/// the ended state means the member hung up and nothing needs saying.
enum CallEndReason {
  /// The caller's coins ran out.
  balanceRanOut,

  /// Neutral "the call ended" (for example the host side of an exhausted
  /// call).
  callEnded,
  connectionLost,

  /// The other side did not answer in time.
  noAnswer,
  declined,
  cancelled,

  /// Blocked or not eligible.
  notConnected,

  /// The member she called stopped being reachable while it rang (the
  /// server's `ineligible`, e.g. she went offline).
  peerUnavailable,
  failed,
  generic,
  peerLeft,

  /// The other side ended an answered call (the server's `hangup`).
  peerEnded,

  /// Joining the media channel failed.
  connectFailed,
  sessionExpired,

  /// An admin ended the call (the server's `admin_ended`).
  adminEnded,
}

/// Why a call could not be started or accepted.
enum CallStartFailureReason {
  /// Microphone (or camera) access was refused this time.
  permissionDenied,

  /// Access is turned off; only the system settings can change it.
  permissionBlocked,
  insufficientCoins,

  /// Calling is switched off on the server.
  unavailable,

  /// The server refused this call (403).
  rejected,

  /// Already on a call (409).
  busy,
  other,
}

/// Result of asking for microphone/camera access.
enum CallPermissionResult { granted, denied, permanentlyDenied }
