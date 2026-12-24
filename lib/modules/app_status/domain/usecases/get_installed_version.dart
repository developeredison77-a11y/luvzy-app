import '../repositories/app_status_repository.dart';

/// The installed app's `versionName`, or null when unknown.
class GetInstalledVersion {
  const GetInstalledVersion(this._repository);

  final AppStatusRepository _repository;

  Future<String?> call() => _repository.installedVersion();
}
