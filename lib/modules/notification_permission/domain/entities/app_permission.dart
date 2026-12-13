/// A phone permission or special access the permissions page can ask for.
/// The declaration order is the order of the rows on the page.
enum AppPermission {
  notifications,

  /// Incoming calls taking over a locked screen (Android 14+, girls only).
  fullScreenCalls,
  camera,
  microphone,

  /// Bluetooth headsets for calls (Android 12+ "Nearby devices").
  nearbyDevices,
  pictureInPicture;

  /// True for the special accesses that have no system prompt: only the
  /// phone settings can turn them on.
  bool get opensSettings => this == fullScreenCalls || this == pictureInPicture;
}

/// What the system reports for one [AppPermission].
enum AppPermissionStatus {
  granted,

  /// Off, and the system may still show its prompt (or it is a special
  /// access that only the settings can change).
  denied,

  /// Off, and the system shows no prompt any more.
  permanentlyDenied,

  /// Does not exist or cannot be changed on this device (older Android,
  /// iOS, no Picture-in-picture): never listed.
  notApplicable;

  bool get isMissing => this == denied || this == permanentlyDenied;
}
