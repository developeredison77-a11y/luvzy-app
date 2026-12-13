import '../../../calls/domain/usecases/get_call_alerts_readiness.dart';
import '../../../auth/domain/entities/account.dart';
import '../../../auth/domain/usecases/get_current_account.dart';
import '../entities/app_permission.dart';
import '../entities/missing_permission.dart';
import '../repositories/app_permissions_repository.dart';

/// The member's account type cannot be read yet (the account is not loaded
/// and could not be fetched). Callers must not decide anything from a
/// partial list.
class MemberRoleUnknown implements Exception {
  const MemberRoleUnknown();
}

/// The permissions that are off right now, in page order. The full-screen
/// incoming call access is listed for girls only (boys never receive calls);
/// the calls module owns that check. The role comes from the signed-in
/// account (auth module), never from the calls module's session cache, which
/// is filled later. Throws [MemberRoleUnknown] when the role is not known.
class GetMissingPermissions {
  const GetMissingPermissions(
    this._repository,
    this._currentAccount,
    this._callReadiness,
  );

  final AppPermissionsRepository _repository;
  final GetCurrentAccount _currentAccount;
  final GetCallAlertsReadiness _callReadiness;

  Future<List<MissingPermission>> call() async {
    final isGirl = await _isGirl();
    final statuses = await _repository.statuses();
    final missing = [
      for (final entry in statuses.entries)
        if (entry.value.isMissing)
          MissingPermission(
            entry.key,
            blocked: entry.value == AppPermissionStatus.permanentlyDenied,
          ),
    ];
    if (isGirl) {
      try {
        if (!(await _callReadiness()).fullScreen) {
          missing.add(const MissingPermission(AppPermission.fullScreenCalls));
        }
      } on Object {
        // An unreadable check is never a reason to nag.
      }
    }
    missing.sort((a, b) => a.permission.index.compareTo(b.permission.index));
    return missing;
  }

  Future<bool> _isGirl() async {
    try {
      final account = await _currentAccount();
      if (account.role.isEmpty) throw const MemberRoleUnknown();
      return account.role == Account.roleGirl;
    } on Object {
      throw const MemberRoleUnknown();
    }
  }
}
