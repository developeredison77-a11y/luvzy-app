abstract interface class DeveloperOptionsRepository {
  /// Whether Developer Options are on. Throws when it cannot be read.
  Future<bool> isEnabled();

  /// The new value whenever the switch flips while the app is alive.
  Stream<bool> watch();

  /// Opens the Developer Options settings; false when nothing opened.
  Future<bool> openSettings();

  Future<void> closeApp();
}
