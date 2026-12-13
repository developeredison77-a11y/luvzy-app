import 'package:equatable/equatable.dart';

sealed class PermissionsPromptTriggerState extends Equatable {
  const PermissionsPromptTriggerState();

  @override
  List<Object?> get props => [];
}

final class PermissionsPromptTriggerIdle extends PermissionsPromptTriggerState {
  const PermissionsPromptTriggerIdle();
}

/// The permissions page is due for the sign-in [sessionId]: open it once.
final class PermissionsPromptTriggerDue extends PermissionsPromptTriggerState {
  const PermissionsPromptTriggerDue(this.sessionId);

  final String sessionId;

  @override
  List<Object?> get props => [sessionId];
}
