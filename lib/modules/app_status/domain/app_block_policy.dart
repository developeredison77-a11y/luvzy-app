import '../../../core/app_info/app_version.dart';
import 'entities/app_block.dart';
import 'entities/app_status.dart';

/// What to do for [status] on an app whose `versionName` is [installed].
/// Pure.
///
/// Precedence: maintenance, migration, forced update, optional update.
/// A disabled update switch skips both update checks.
/// The effective minimum version is `latest_version` when the mode is
/// mandatory and a latest version is set, otherwise `minimum_version`.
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
  final latest = update.latestVersion;
  final minimum = update.mode == UpdateMode.mandatory && latest != null
      ? latest
      : update.minimumVersion;
  if (isOlderVersion(installed, minimum)) {
    return AppBlockForcedUpdate(
      requiredVersion: minimum,
      storeUrl: update.storeUrl,
      message: update.message,
    );
  }
  if (latest != null && isOlderVersion(installed, latest)) {
    return AppBlockOptionalUpdate(
      latestVersion: latest,
      storeUrl: update.storeUrl,
      message: update.message,
    );
  }
  return const AppBlockNone();
}
