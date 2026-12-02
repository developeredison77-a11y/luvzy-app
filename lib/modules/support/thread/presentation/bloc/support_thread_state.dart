import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/support_request.dart';

sealed class SupportThreadState extends Equatable {
  const SupportThreadState();

  @override
  List<Object?> get props => [];
}

final class SupportThreadInitial extends SupportThreadState {
  const SupportThreadInitial();
}

final class SupportThreadLoading extends SupportThreadState {
  const SupportThreadLoading();
}

/// The reference is malformed, or the server does not know it for this
/// member (404). It is not asked for again.
final class SupportThreadNotFound extends SupportThreadState {
  const SupportThreadNotFound();
}

final class SupportThreadFailure extends SupportThreadState {
  const SupportThreadFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

class SupportThreadLoaded extends SupportThreadState {
  const SupportThreadLoaded(this.thread, {this.sending = false});

  final SupportThread thread;

  /// A reply is being sent (the send button is disabled).
  final bool sending;

  @override
  List<Object?> get props => [thread, sending];
}

/// The reply was sent (the field can be cleared).
final class SupportThreadMessageSent extends SupportThreadLoaded {
  const SupportThreadMessageSent(super.thread);
}

/// Sending the reply failed; the text stays in the field.
final class SupportThreadSendFailed extends SupportThreadLoaded {
  const SupportThreadSendFailed(super.thread, this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}
