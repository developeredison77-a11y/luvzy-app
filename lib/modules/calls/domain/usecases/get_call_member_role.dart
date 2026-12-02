import '../repositories/call_repository.dart';

/// The signed-in member's account type (`boy`/`girl`), null when unknown.
class GetCallMemberRole {
  const GetCallMemberRole(this._repository);

  final CallRepository _repository;

  String? call() => _repository.memberRole;
}
