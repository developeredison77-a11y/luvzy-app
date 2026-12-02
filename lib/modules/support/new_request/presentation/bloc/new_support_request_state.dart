import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/support_request.dart';
import '../../../domain/entities/support_rules.dart';

/// The default topic, as on the website.
const defaultSupportTopic = SupportTopic.account;

sealed class NewSupportRequestState extends Equatable {
  const NewSupportRequestState(this.topic);

  final SupportTopic topic;

  @override
  List<Object?> get props => [topic];
}

/// Filling in the form. [subjectIssue] and [messageIssue] are shown after
/// the first submit.
final class NewSupportRequestEditing extends NewSupportRequestState {
  const NewSupportRequestEditing(
    super.topic, {
    this.checked = false,
    this.subjectIssue,
    this.messageIssue,
  });

  /// The form was submitted once, so fields are checked while typing.
  final bool checked;
  final SupportFieldIssue? subjectIssue;
  final SupportFieldIssue? messageIssue;

  @override
  List<Object?> get props => [topic, checked, subjectIssue, messageIssue];
}

final class NewSupportRequestSubmitting extends NewSupportRequestState {
  const NewSupportRequestSubmitting(super.topic);
}

/// The server refused. 422 field messages are under `failure.fieldErrors`
/// (`subject`, `message`, `topic`); 429 means wait a minute.
final class NewSupportRequestFailure extends NewSupportRequestState {
  const NewSupportRequestFailure(super.topic, this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [topic, failure];
}

final class NewSupportRequestSuccess extends NewSupportRequestState {
  const NewSupportRequestSuccess(super.topic, this.thread);

  final SupportThread thread;

  @override
  List<Object?> get props => [topic, thread];
}
