import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/support_rules.dart';
import '../../../domain/usecases/create_support_request.dart';
import 'new_support_request_event.dart';
import 'new_support_request_state.dart';

/// A new contact request: topic, subject, message.
class NewSupportRequestBloc
    extends Bloc<NewSupportRequestEvent, NewSupportRequestState> {
  NewSupportRequestBloc({required CreateSupportRequest createRequest})
    : _createRequest = createRequest,
      super(const NewSupportRequestEditing(defaultSupportTopic)) {
    on<NewSupportTopicSelected>(_onTopic);
    on<NewSupportFieldsChanged>(_onFieldsChanged);
    on<NewSupportSubmitted>(_onSubmitted);
  }

  final CreateSupportRequest _createRequest;

  bool get _locked =>
      state is NewSupportRequestSubmitting || state is NewSupportRequestSuccess;

  void _onTopic(
    NewSupportTopicSelected event,
    Emitter<NewSupportRequestState> emit,
  ) {
    if (_locked) return;
    final current = state;
    emit(
      current is NewSupportRequestEditing
          ? NewSupportRequestEditing(
              event.topic,
              checked: current.checked,
              subjectIssue: current.subjectIssue,
              messageIssue: current.messageIssue,
            )
          : NewSupportRequestEditing(event.topic, checked: true),
    );
  }

  void _onFieldsChanged(
    NewSupportFieldsChanged event,
    Emitter<NewSupportRequestState> emit,
  ) {
    // A server refusal is hidden by the page per edited field; here only the
    // form's own issues are cleared, for the edited field alone.
    final current = state;
    if (current is! NewSupportRequestEditing) return;
    final subject = event.field == 'subject' ? null : current.subjectIssue;
    final message = event.field == 'message' ? null : current.messageIssue;
    if (subject == current.subjectIssue && message == current.messageIssue) {
      return;
    }
    emit(
      NewSupportRequestEditing(
        current.topic,
        checked: true,
        subjectIssue: subject,
        messageIssue: message,
      ),
    );
  }

  Future<void> _onSubmitted(
    NewSupportSubmitted event,
    Emitter<NewSupportRequestState> emit,
  ) async {
    if (_locked) return;
    final topic = state.topic;
    final issues = SupportRules.validate(event.subject, event.message);
    if (!issues.isValid) {
      emit(
        NewSupportRequestEditing(
          topic,
          checked: true,
          subjectIssue: issues.subject,
          messageIssue: issues.message,
        ),
      );
      return;
    }
    emit(NewSupportRequestSubmitting(topic));
    try {
      final thread = await _createRequest(
        topic: topic,
        subject: event.subject,
        message: event.message,
      );
      emit(NewSupportRequestSuccess(topic, thread));
    } on Failure catch (failure) {
      emit(NewSupportRequestFailure(topic, failure));
    }
  }
}
