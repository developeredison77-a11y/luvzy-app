import '../../domain/entities/app_status.dart';

/// Parses `GET /app-status` (`data.android`). Odd or missing fields fall back
/// to "off" / null; nothing here throws.
abstract final class AppStatusModel {
  /// The Android status in [response], or null when the answer has no
  /// readable `data.android` object.
  static AppStatus? fromResponse(Map<String, Object?> response) {
    final data = _map(response['data']);
    final android = _map(data?['android']);
    if (android == null) return null;
    final update = _map(android['update']);
    return AppStatus(
      maintenance: maintenance(_map(android['maintenance'])),
      migration: migration(_map(android['migration'])),
      update: UpdateStatus(
        enabled: update?['enabled'] != false,
        latestVersion: _text(update?['latest_version']),
        minimumVersion: _text(update?['minimum_version']),
        mode: update?['mode'] == 'mandatory'
            ? UpdateMode.mandatory
            : UpdateMode.optional,
        storeUrl: _text(update?['store_url']),
        message: _text(update?['message']),
      ),
      updatedAt: _text(data?['updated_at']),
    );
  }

  /// A `maintenance` object (also found in a 503 body).
  static MaintenanceStatus maintenance(Map<String, Object?>? json) =>
      json == null
      ? const MaintenanceStatus.off()
      : MaintenanceStatus(
          enabled: json['enabled'] == true,
          title: _text(json['title']),
          description: _text(json['description']),
          restoreMessage: _text(json['restore_message']),
        );

  static MigrationStatus migration(Map<String, Object?>? json) => json == null
      ? const MigrationStatus.off()
      : MigrationStatus(
          enabled: json['enabled'] == true,
          appName: _text(json['app_name']),
          packageId: _text(json['package_id']),
          storeUrl: _text(json['store_url']),
          title: _text(json['title']),
          description: _text(json['description']),
        );

  static Map<String, Object?>? _map(Object? value) =>
      value is Map ? Map<String, Object?>.from(value) : null;

  static String? _text(Object? value) {
    if (value is! String) return null;
    final text = value.trim();
    return text.isEmpty ? null : text;
  }
}
