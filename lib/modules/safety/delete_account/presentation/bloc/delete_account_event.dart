import 'package:equatable/equatable.dart';

sealed class DeleteAccountEvent extends Equatable {
  const DeleteAccountEvent();

  @override
  List<Object?> get props => [];
}

/// The member typed in the confirmation field.
final class DeleteAccountConfirmationChanged extends DeleteAccountEvent {
  const DeleteAccountConfirmationChanged(this.text);

  final String text;

  @override
  List<Object?> get props => [text];
}

/// Close the account with the optional [reason].
final class DeleteAccountSubmitted extends DeleteAccountEvent {
  const DeleteAccountSubmitted({this.reason = ''});

  final String reason;

  @override
  List<Object?> get props => [reason];
}
