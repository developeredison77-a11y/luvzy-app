import '../../../core/app_info/app_version.dart';
import 'entities/app_block.dart';
import 'entities/app_status.dart';

/// What to do for [status] on an app whose `versionName` is [installed].
/// Pure.
///
/// Precedence: maintenance, migration, then the update.
/// A disabled update switch skips the update check in both modes.
/// The update version is `latest_version`, or `minimum_version` when no
/// latest version is set. An app older than it gets, by the update type:
/// - mandatory: the blocking update screen;
/// - optional: the Update now / Later prompt, never a block.
/// Versions that are missing or cannot be read never block.
AppBlock decideAppBlock(AppStatus? status, String? installed) {
  if (status == null) return const AppBlockNone();
  final maintenance = status.maintenance;
  if (maintenance.enabled) {
    return AppBlockMaintenance(
      title: maintenance.title,
      description: maintenance.description,
      restoreMessage: maintenance.restoreMessage,
    );
  }
  final migration = status.migration;
  if (migration.enabled) {
    return AppBlockMigration(
      appName: migration.appName,
      storeUrl: migration.storeUrl,
      title: migration.title,
      description: migration.description,
    );
  }
  final update = status.update;
  if (!update.enabled) return const AppBlockNone();
  final target = update.latestVersion ?? update.minimumVersion;
  if (target == null || !isOlderVersion(installed, target)) {
    return const AppBlockNone();
  }
  return switch (update.mode) {
    UpdateMode.mandatory => AppBlockForcedUpdate(
      requiredVersion: target,
      storeUrl: update.storeUrl,
      message: update.message,
    ),
    UpdateMode.optional => AppBlockOptionalUpdate(
      latestVersion: target,
      storeUrl: update.storeUrl,
      message: update.message,
    ),
  };
}
