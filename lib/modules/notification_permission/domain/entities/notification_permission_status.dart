/// The operating system's notification permission for LUVZY.
enum NotificationPermissionStatus {
  granted,

  /// Asked and refused; the system may still show its prompt once more.
  denied,

  /// Refused for good (or switched off in the phone settings): the system
  /// shows no prompt, only the settings page can turn it on.
  permanentlyDenied,

  /// Never asked.
  notDetermined;

  bool get isGranted => this == granted;

  /// What the server stores with the device: `granted`, `denied` or
  /// `unknown`.
  String get wireValue => switch (this) {
    granted => 'granted',
    denied || permanentlyDenied => 'denied',
    notDetermined => 'unknown',
  };
}
