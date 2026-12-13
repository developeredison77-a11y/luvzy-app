import 'package:equatable/equatable.dart';

import '../../../domain/entities/support_request.dart';

sealed class NewSupportRequestEvent extends Equatable {
  const NewSupportRequestEvent();

  @override
  List<Object?> get props => [];
}

final class NewSupportTopicSelected extends NewSupportRequestEvent {
  const NewSupportTopicSelected(this.topic);

  final SupportTopic topic;

  @override
  List<Object?> get props => [topic];
}

/// The member edited [field] (`subject` or `message`): that field's own
/// message goes away at once, the other field's stays.
final class NewSupportFieldsChanged extends NewSupportRequestEvent {
  const NewSupportFieldsChanged(this.field);

  final String field;

  @override
  List<Object?> get props => [field];
}

final class NewSupportSubmitted extends NewSupportRequestEvent {
  const NewSupportSubmitted({required this.subject, required this.message});

  final String subject;
  final String message;

  @override
  List<Object?> get props => [subject, message];
}
