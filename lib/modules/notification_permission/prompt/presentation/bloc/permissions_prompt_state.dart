import 'package:equatable/equatable.dart';

import '../../../domain/entities/app_permission.dart';

/// One row of the page. [opensSettings]: the button opens the phone
/// settings (special access, a permission the system will not ask for any
/// more) instead of showing the system prompt.
class PermissionPromptRow extends Equatable {
  const PermissionPromptRow(this.permission, {required this.opensSettings});

  final AppPermission permission;
  final bool opensSettings;

  @override
  List<Object?> get props => [permission, opensSettings];
}

sealed class PermissionsPromptState extends Equatable {
  const PermissionsPromptState();

  @override
  List<Object?> get props => [];
}

final class PermissionsPromptInitial extends PermissionsPromptState {
  const PermissionsPromptInitial();
}

/// The page lists [rows], every permission that is still off.
final class PermissionsPromptReady extends PermissionsPromptState {
  const PermissionsPromptReady(this.rows);

  final List<PermissionPromptRow> rows;

  @override
  List<Object?> get props => [rows];
}

/// The system prompt for [requesting] is open.
final class PermissionsPromptRequesting extends PermissionsPromptState {
  const PermissionsPromptRequesting(this.rows, this.requesting);

  final List<PermissionPromptRow> rows;
  final AppPermission requesting;

  @override
  List<Object?> get props => [rows, requesting];
}

/// The page is done and closes. [allOn]: nothing is left to turn on.
final class PermissionsPromptDone extends PermissionsPromptState {
  const PermissionsPromptDone({required this.allOn});

  final bool allOn;

  @override
  List<Object?> get props => [allOn];
}
