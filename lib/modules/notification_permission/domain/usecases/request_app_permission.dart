import '../entities/app_permission.dart';
import '../repositories/app_permissions_repository.dart';

/// Shows the system prompt for a runtime permission; returns the status.
class RequestAppPermission {
  const RequestAppPermission(this._repository);

  final AppPermissionsRepository _repository;

  Future<AppPermissionStatus> call(AppPermission permission) =>
      _repository.request(permission);
}
