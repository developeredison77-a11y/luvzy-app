import '../../../../core/errors/failure.dart';

extension DiscoveryFailure on Failure {
  /// The server answered 403: the member's own profile (date of birth, city)
  /// is not complete enough to browse other members.
  bool get profileIncomplete => kind == FailureKind.forbidden;
}
