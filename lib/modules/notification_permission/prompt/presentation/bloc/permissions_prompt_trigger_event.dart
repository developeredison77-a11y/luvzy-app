import 'package:equatable/equatable.dart';

sealed class PermissionsPromptTriggerEvent extends Equatable {
  const PermissionsPromptTriggerEvent();

  @override
  List<Object?> get props => [];
}

/// A signed-in member is on the Home page.
final class PermissionsPromptHomeReached extends PermissionsPromptTriggerEvent {
  const PermissionsPromptHomeReached();
}
