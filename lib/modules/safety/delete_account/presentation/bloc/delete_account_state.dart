import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';

sealed class DeleteAccountState extends Equatable {
  const DeleteAccountState();

  /// The confirmation word was typed exactly, so the request may be sent.
  bool get canSubmit => false;

  @override
  List<Object?> get props => [];
}

/// Filling in the form.
final class DeleteAccountEditing extends DeleteAccountState {
  const DeleteAccountEditing({this.confirmed = false});

  final bool confirmed;

  @override
  bool get canSubmit => confirmed;

  @override
  List<Object?> get props => [confirmed];
}

final class DeleteAccountSubmitting extends DeleteAccountState {
  const DeleteAccountSubmitting();
}

/// The server refused (for example a 422 "finish your call first"). The
/// account and the session are unchanged.
final class DeleteAccountFailure extends DeleteAccountState {
  const DeleteAccountFailure(this.failure, {this.confirmed = true});

  final Failure failure;
  final bool confirmed;

  @override
  bool get canSubmit => confirmed;

  @override
  List<Object?> get props => [failure, confirmed];
}

/// The account is closed and the local session dropped.
final class DeleteAccountSuccess extends DeleteAccountState {
  const DeleteAccountSuccess({this.serverMessage});

  /// The server's confirmation, shown as received.
  final String? serverMessage;

  @override
  List<Object?> get props => [serverMessage];
}
