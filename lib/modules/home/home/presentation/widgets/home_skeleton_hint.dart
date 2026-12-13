import 'package:equatable/equatable.dart';

import '../../../../auth/domain/entities/account.dart';

/// What Home knows before its own profile arrives: the signed-in account's
/// role and first name, taken from the auth gate at the route. It picks the
/// boy or girl skeleton and sizes the greeting's bar.
class HomeSkeletonHint extends Equatable {
  const HomeSkeletonHint({required this.role, required this.firstName});

  /// `boy` or `girl`, mapped like the profile's role (empty means boy).
  final String role;
  final String firstName;

  bool get isGirl => role == Account.roleGirl;

  /// The hint for [account]; null when the app started offline and the
  /// account is not known yet.
  static HomeSkeletonHint? fromAccount(Account? account) {
    if (account == null) return null;
    final names = account.name.trim().split(RegExp(r'\s+'));
    return HomeSkeletonHint(
      role: account.role.isEmpty ? Account.roleBoy : account.role,
      firstName: names.first,
    );
  }

  @override
  List<Object?> get props => [role, firstName];
}
