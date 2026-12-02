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

/// The member edited a field: re-checks it once the form was submitted.
final class NewSupportFieldsChanged extends NewSupportRequestEvent {
  const NewSupportFieldsChanged({required this.subject, required this.message});

  final String subject;
  final String message;

  @override
  List<Object?> get props => [subject, message];
}

final class NewSupportSubmitted extends NewSupportRequestEvent {
  const NewSupportSubmitted({required this.subject, required this.message});

  final String subject;
  final String message;

  @override
  List<Object?> get props => [subject, message];
}
