import 'package:equatable/equatable.dart';

/// What the app status asks the app to do right now.
sealed class AppBlock extends Equatable {
  const AppBlock();

  @override
  List<Object?> get props => [];
}

/// Nothing: the app works normally.
final class AppBlockNone extends AppBlock {
  const AppBlockNone();
}

/// A newer version exists; the member may postpone it.
final class AppBlockOptionalUpdate extends AppBlock {
  const AppBlockOptionalUpdate({
    required this.latestVersion,
    this.storeUrl,
    this.message,
  });

  final String latestVersion;
  final String? storeUrl;
  final String? message;

  @override
  List<Object?> get props => [latestVersion, storeUrl, message];
}

/// Blocks the app until it is updated.
final class AppBlockForcedUpdate extends AppBlock {
  const AppBlockForcedUpdate({
    this.requiredVersion,
    this.storeUrl,
    this.message,
  });

  final String? requiredVersion;
  final String? storeUrl;
  final String? message;

  @override
  List<Object?> get props => [requiredVersion, storeUrl, message];
}

/// Blocks the app: it moved to another Play Store listing.
final class AppBlockMigration extends AppBlock {
  const AppBlockMigration({
    this.appName,
    this.storeUrl,
    this.title,
    this.description,
  });

  final String? appName;
  final String? storeUrl;
  final String? title;
  final String? description;

  @override
  List<Object?> get props => [appName, storeUrl, title, description];
}

/// Blocks the app: the service is down for maintenance.
final class AppBlockMaintenance extends AppBlock {
  const AppBlockMaintenance({
    this.title,
    this.description,
    this.restoreMessage,
  });

  final String? title;
  final String? description;
  final String? restoreMessage;

  @override
  List<Object?> get props => [title, description, restoreMessage];
}
