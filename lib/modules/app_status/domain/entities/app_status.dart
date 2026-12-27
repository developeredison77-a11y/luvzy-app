import 'package:equatable/equatable.dart';

/// Maintenance switch with its optional texts.
class MaintenanceStatus extends Equatable {
  const MaintenanceStatus({
    required this.enabled,
    this.title,
    this.description,
    this.restoreMessage,
  });

  const MaintenanceStatus.off() : this(enabled: false);

  final bool enabled;
  final String? title;
  final String? description;

  /// Optional note about when the service returns.
  final String? restoreMessage;

  @override
  List<Object?> get props => [enabled, title, description, restoreMessage];
}

/// Move to a new app (another Play Store listing).
class MigrationStatus extends Equatable {
  const MigrationStatus({
    required this.enabled,
    this.appName,
    this.packageId,
    this.storeUrl,
    this.title,
    this.description,
  });

  const MigrationStatus.off() : this(enabled: false);

  final bool enabled;
  final String? appName;
  final String? packageId;
  final String? storeUrl;
  final String? title;
  final String? description;

  @override
  List<Object?> get props => [
    enabled,
    appName,
    packageId,
    storeUrl,
    title,
    description,
  ];
}

enum UpdateMode { optional, mandatory }

/// Version rules for this platform.
class UpdateStatus extends Equatable {
  const UpdateStatus({
    this.enabled = true,
    this.latestVersion,
    this.minimumVersion,
    this.mode = UpdateMode.optional,
    this.storeUrl,
    this.message,
  });

  /// Update checks on or off. Off: no forced and no optional update.
  final bool enabled;
  final String? latestVersion;
  final String? minimumVersion;
  final UpdateMode mode;
  final String? storeUrl;
  final String? message;

  @override
  List<Object?> get props => [
    enabled,
    latestVersion,
    minimumVersion,
    mode,
    storeUrl,
    message,
  ];
}

/// The server's rules for what this app version may do.
class AppStatus extends Equatable {
  const AppStatus({
    this.maintenance = const MaintenanceStatus.off(),
    this.migration = const MigrationStatus.off(),
    this.update = const UpdateStatus(),
    this.updatedAt,
  });

  final MaintenanceStatus maintenance;
  final MigrationStatus migration;
  final UpdateStatus update;
  final String? updatedAt;

  @override
  List<Object?> get props => [maintenance, migration, update, updatedAt];
}
