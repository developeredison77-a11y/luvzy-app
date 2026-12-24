import '../entities/app_status.dart';
import '../repositories/app_status_repository.dart';

/// Reads the server's app status.
class GetAppStatus {
  const GetAppStatus(this._repository);

  final AppStatusRepository _repository;

  Future<AppStatus> call() => _repository.fetch();
}
