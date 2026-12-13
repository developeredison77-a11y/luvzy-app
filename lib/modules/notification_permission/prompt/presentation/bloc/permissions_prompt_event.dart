import 'package:equatable/equatable.dart';

import '../../../domain/entities/app_permission.dart';

sealed class PermissionsPromptEvent extends Equatable {
  const PermissionsPromptEvent();

  @override
  List<Object?> get props => [];
}

/// The permissions page opened.
final class PermissionsPromptStarted extends PermissionsPromptEvent {
  const PermissionsPromptStarted();
}

/// The app came back to the foreground (maybe from the phone settings).
final class PermissionsPromptResumed extends PermissionsPromptEvent {
  const PermissionsPromptResumed();
}

/// "Allow" (or "Open settings") on one row.
final class PermissionsPromptAllowPressed extends PermissionsPromptEvent {
  const PermissionsPromptAllowPressed(this.permission);

  final AppPermission permission;

  @override
  List<Object?> get props => [permission];
}

/// "Not now".
final class PermissionsPromptDeclined extends PermissionsPromptEvent {
  const PermissionsPromptDeclined();
}
