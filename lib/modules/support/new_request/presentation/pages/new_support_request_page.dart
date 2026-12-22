import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/edited_fields.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/unsaved_changes_guard.dart';
import '../../../domain/entities/support_request.dart';
import '../../../domain/entities/support_rules.dart';
import '../../../requests/presentation/widgets/support_labels.dart';
import '../bloc/new_support_request_bloc.dart';
import '../bloc/new_support_request_event.dart';
import '../bloc/new_support_request_state.dart';

/// Writes a new contact request: topic, subject, message
/// (`POST /support/requests`, 5 a minute). Website: `ContactUsPage.tsx`.
class NewSupportRequestPage extends StatefulWidget {
  const NewSupportRequestPage({super.key});

  @override
  State<NewSupportRequestPage> createState() => _NewSupportRequestPageState();
}

class _NewSupportRequestPageState extends State<NewSupportRequestPage> {
  final _subject = TextEditingController();
  final _message = TextEditingController();

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  /// A refusal's per-field messages the member has edited since.
  final _fields = EditedFields();

  void _changed(String field) {
    if (_fields.edited(field)) setState(() {});
    context.read<NewSupportRequestBloc>().add(NewSupportFieldsChanged(field));
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    setState(_fields.reset);
    context.read<NewSupportRequestBloc>().add(
      NewSupportSubmitted(subject: _subject.text, message: _message.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return ListenableBuilder(
      listenable: Listenable.merge([_subject, _message]),
      builder: (context, child) => UnsavedChangesGuard(
        dirty:
            _subject.text.trim().isNotEmpty || _message.text.trim().isNotEmpty,
        onDiscard: _leave,
        child: child!,
      ),
      child: _scaffold(l10n),
    );
  }

  void _leave() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.supportRequests);

  Widget _scaffold(AppText l10n) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.commonActionBack,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () async {
            if (!await Navigator.maybePop(context) && context.mounted) {
              _leave();
            }
          },
        ),
        title: Text(l10n.supportNewRequest),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<NewSupportRequestBloc, NewSupportRequestState>(
          listenWhen: (previous, current) =>
              current is NewSupportRequestSuccess ||
              current is NewSupportRequestFailure,
          listener: (context, state) {
            final l10n = appText;
            switch (state) {
              case NewSupportRequestSuccess(:final thread):
                AppToast.success(context, l10n.supportRequestSent);
                context.pushReplacement(
                  AppRoutes.supportThreadFor(thread.reference),
                );
              case NewSupportRequestFailure(:final failure):
                if (_subjectServerError(failure) == null &&
                    _messageServerError(failure) == null &&
                    _topicServerError(failure) == null) {
                  AppToast.error(context, _formError(l10n, failure));
                }
              default:
                break;
            }
          },
          builder: (context, state) {
            final busy =
                state is NewSupportRequestSubmitting ||
                state is NewSupportRequestSuccess;
            final failure = state is NewSupportRequestFailure
                ? state.failure
                : null;
            final editing = state is NewSupportRequestEditing ? state : null;
            final topicError = failure == null
                ? null
                : _fields.visible('topic', _topicServerError(failure));
            final bloc = context.read<NewSupportRequestBloc>();
            return PageScroll(
              children: [
                PageHeading(
                  eyebrow: l10n.supportEyebrow,
                  title: l10n.supportNewRequest,
                  subtitle: l10n.supportNewRequestSubtitle,
                ),
                Text(l10n.supportTopicLabel, style: Styles.quicksand14Bold),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final topic in SupportTopic.values)
                      ChoiceChip(
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        avatar: Icon(supportTopicIcon(topic), size: 18),
                        label: Text(supportTopicLabel(l10n, topic)),
                        selected: state.topic == topic,
                        onSelected: busy
                            ? null
                            : (_) {
                                if (_fields.edited('topic')) setState(() {});
                                bloc.add(NewSupportTopicSelected(topic));
                              },
                      ),
                  ],
                ),
                if (topicError != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                    child: Text(
                      topicError,
                      style: Styles.quicksand12.copyWith(color: Palette.danger),
                    ),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: _subject,
                  enabled: !busy,
                  maxLength: SupportRules.subjectMax,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _changed('subject'),
                  decoration: InputDecoration(
                    labelText: l10n.supportSubjectLabel,
                    hintText: l10n.supportSubjectHint,
                    errorText: failure != null
                        ? _fields.visible(
                            'subject',
                            _subjectServerError(failure),
                          )
                        : _issueText(
                            l10n,
                            editing?.subjectIssue,
                            min: SupportRules.subjectMin,
                            max: SupportRules.subjectMax,
                            subject: true,
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _message,
                  enabled: !busy,
                  maxLength: SupportRules.messageMax,
                  minLines: 4,
                  maxLines: 8,
                  onChanged: (_) => _changed('message'),
                  decoration: InputDecoration(
                    labelText: l10n.supportMessageLabel,
                    hintText: l10n.supportMessageHint,
                    alignLabelWithHint: true,
                    errorText: failure != null
                        ? _fields.visible(
                            'message',
                            _messageServerError(failure),
                          )
                        : _issueText(
                            l10n,
                            editing?.messageIssue,
                            min: SupportRules.messageMin,
                            max: SupportRules.messageMax,
                            subject: false,
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                GradientButton(
                  label: busy ? l10n.supportSending : l10n.supportSendRequest,
                  icon: Icons.send_rounded,
                  busy: busy,
                  onPressed: _submit,
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.supportResponseTime,
                  style: Styles.quicksand12,
                  textAlign: TextAlign.center,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static String? _subjectServerError(Failure failure) =>
      failure.fieldError('subject');

  static String? _messageServerError(Failure failure) =>
      failure.fieldError('message');

  static String? _topicServerError(Failure failure) =>
      failure.fieldError('topic');

  /// A refusal that is not about a field: the rate limit (5 a minute), or
  /// the connection.
  static String _formError(AppText l10n, Failure failure) {
    if (failure.kind == FailureKind.rateLimited) return l10n.errorsRateLimited;
    return l10n.failureMessage(failure);
  }

  static String? _issueText(
    AppText l10n,
    SupportFieldIssue? issue, {
    required int min,
    required int max,
    required bool subject,
  }) => switch (issue) {
    null => null,
    SupportFieldIssue.required =>
      subject ? l10n.supportSubjectRequired : l10n.supportMessageRequired,
    SupportFieldIssue.tooShort =>
      subject ? l10n.supportSubjectMin(min) : l10n.supportMessageMin(min),
    SupportFieldIssue.tooLong =>
      subject ? l10n.supportSubjectMax(max) : l10n.supportMessageMax(max),
  };
}
