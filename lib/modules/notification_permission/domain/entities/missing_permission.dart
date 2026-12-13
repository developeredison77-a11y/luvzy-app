import 'package:equatable/equatable.dart';

import 'app_permission.dart';

/// A permission that is off right now. [blocked]: the system will not show
/// its prompt, so only the phone settings can turn it on.
class MissingPermission extends Equatable {
  const MissingPermission(this.permission, {this.blocked = false});

  final AppPermission permission;
  final bool blocked;

  @override
  List<Object?> get props => [permission, blocked];
}
