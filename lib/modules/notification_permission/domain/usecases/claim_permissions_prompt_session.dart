import '../repositories/app_permissions_repository.dart';

/// Records that the permissions page was considered for the sign-in
/// [sessionId]. True only the first time, so the page is offered once per
/// login or registration and never again after an app restart.
class ClaimPermissionsPromptSession {
  const ClaimPermissionsPromptSession(this._repository);

  final AppPermissionsRepository _repository;

  Future<bool> call(String sessionId) =>
      _repository.claimPromptSession(sessionId);
}
