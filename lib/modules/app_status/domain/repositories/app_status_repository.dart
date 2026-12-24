import '../entities/app_status.dart';

/// The server's app status (public, no sign-in) and the host app's identity.
/// Throws a `Failure` when a call fails.
abstract interface class AppStatusRepository {
  /// `GET /app-status`, the Android section.
  Future<AppStatus> fetch();

  /// Fires when realtime says the status changed (or the socket came back).
  Stream<void> watchRealtimeChanges();

  /// Fires when an API answer (426, 503 maintenance) says it changed.
  Stream<void> watchHints();

  /// Installed `versionName`, or null when unknown.
  Future<String?> installedVersion();

  /// Opens [url] in the Play Store; false when it could not be opened.
  Future<bool> openStore(String url);
}
