import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/edited_fields.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/blocked_member.dart';
import '../../../domain/entities/member_report.dart';
import '../bloc/report_member_bloc.dart';
import '../bloc/report_member_event.dart';
import '../bloc/report_member_state.dart';

/// Who is reported, and from where.
class ReportTarget extends Equatable {
  const ReportTarget({
    required this.userId,
    required this.name,
    this.blockScope,
    this.conversationId,
    this.messageIds = const [],
    this.source,
    this.callId,
    this.storyCommentId,
  });

  final int userId;

  /// The member's display name (used in "Also block {name}").
  final String name;

  /// How far "also block" goes; null blocks on all of LUVZY (a chat passes
  /// [BlockScope.chat] for a messages-only block).
  final BlockScope? blockScope;

  /// From a chat: the conversation and the other member's messages (at most
  /// 20) to attach.
  final int? conversationId;
  final List<int> messageIds;

  /// Where the report is made from, with the call or story comment it is
  /// about.
  final ReportSource? source;
  final int? callId;
  final int? storyCommentId;

  @override
  List<Object?> get props => [
    userId,
    name,
    blockScope,
    conversationId,
    messageIds,
    source,
    callId,
    storyCommentId,
  ];
}

/// What happened after a report was sent.
class ReportOutcome extends Equatable {
  const ReportOutcome({required this.duplicate, required this.blocked});

  /// The member had already reported this profile for the same reason.
  final bool duplicate;

  /// The member is now blocked (the caller should leave their page).
  final bool blocked;

  @override
  List<Object?> get props => [duplicate, blocked];
}

/// Opens the report sheet for [target]: category, optional details, "also
/// block", `POST /safety/reports`. Shows the result as a toast. Returns null
/// when the member closed the sheet without sending. [bloc] is closed with
/// the sheet; other modules open it through `SafetySheets.report`.
Future<ReportOutcome?> showReportMemberSheet(
  BuildContext context, {
  required ReportMemberBloc bloc,
  required ReportTarget target,
}) => showModalBottomSheet<ReportOutcome>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => BlocProvider<ReportMemberBloc>(
    create: (_) => bloc,
    child: ReportMemberSheet(target: target),
  ),
);

/// The report form shown by [showReportMemberSheet].
class ReportMemberSheet extends StatefulWidget {
  const ReportMemberSheet({required this.target, super.key});

  final ReportTarget target;

  @override
  State<ReportMemberSheet> createState() => _ReportMemberSheetState();
}

class _ReportMemberSheetState extends State<ReportMemberSheet> {
  /// Longest `details` text the backend accepts.
  static const _detailsLimit = 1000;

  final _details = TextEditingController();

  /// Hides the server's details message once the member edits the details.
  final _fields = EditedFields();

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  void _send() {
    final target = widget.target;
    setState(_fields.reset);
    context.read<ReportMemberBloc>().add(
      ReportSubmitted(
        userId: target.userId,
        details: _details.text,
        blockScope: target.blockScope,
        conversationId: target.conversationId,
        messageIds: target.messageIds,
        source: target.source,
        callId: target.callId,
        storyCommentId: target.storyCommentId,
      ),
    );
  }

  Widget _categoryTile(
    ReportMemberBloc bloc,
    ReportMemberState state,
    ReportCategory category,
    bool sending,
  ) => ListTile(
    minTileHeight: 48,
    leading: const Icon(Icons.flag_outlined, color: Palette.gold),
    title: Text(reportCategoryLabel(appText, category)),
    trailing: state.category == category
        ? const Icon(Icons.check_rounded, color: Palette.violet)
        : null,
    selected: state.category == category,
    enabled: !sending,
    onTap: () => bloc.add(ReportCategorySelected(category)),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final name = widget.target.name;
    return BlocConsumer<ReportMemberBloc, ReportMemberState>(
      listenWhen: (previous, current) =>
          current is ReportSent || current is ReportFailed,
      listener: (context, state) {
        final l10n = appText;
        switch (state) {
          case ReportSent(:final result):
            final message = switch ((result.duplicate, result.blocked)) {
              (true, true) => l10n.safetyReportDuplicateBlocked(name),
              (true, false) => l10n.safetyReportDuplicate,
              (false, true) => l10n.safetyReportSentBlocked(name),
              (false, false) => l10n.safetyReportSent,
            };
            AppToast.success(context, message);
            Navigator.of(context).pop(
              ReportOutcome(
                duplicate: result.duplicate,
                blocked: result.blocked,
              ),
            );
          case ReportFailed(:final failure):
            // A message about the category or details shows by that field.
            if (failure.kind == FailureKind.rateLimited ||
                (failure.fieldError('category') == null &&
                    failure.fieldError('details') == null)) {
              AppToast.error(context, safetyFailureText(l10n, failure));
            }
          default:
            break;
        }
      },
      builder: (context, state) {
        final sending = state is ReportSending;
        final bloc = context.read<ReportMemberBloc>();
        final failure = state is ReportFailed ? state.failure : null;
        final categoryError = failure?.fieldError('category');
        final detailsError = _fields.visible(
          'details',
          failure?.fieldError('details'),
        );
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.safetyReportTitle,
                      style: Styles.quicksand17Bold,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                  child: Text(
                    l10n.safetyReportSubtitle,
                    style: Styles.quicksand13,
                  ),
                ),
                for (final category in ReportCategory.values)
                  if (!category.childSafety)
                    _categoryTile(bloc, state, category, sending),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.safetyReportChildSafetyGroup,
                      style: Styles.quicksand14Bold,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 2),
                  child: Text(
                    l10n.safetyReportEmergencyHelper,
                    style: Styles.quicksand12,
                  ),
                ),
                for (final category in ReportCategory.values)
                  if (category.childSafety)
                    _categoryTile(bloc, state, category, sending),
                if (categoryError != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
                    child: Text(
                      categoryError,
                      style: Styles.quicksand12.copyWith(color: Palette.danger),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: TextField(
                    controller: _details,
                    enabled: !sending,
                    maxLength: _detailsLimit,
                    minLines: 2,
                    maxLines: 4,
                    onChanged: (_) {
                      if (_fields.edited('details')) setState(() {});
                    },
                    decoration: InputDecoration(
                      labelText: l10n.safetyReportDetailsLabel,
                      hintText: l10n.safetyReportDetailsHint,
                      errorText: detailsError,
                    ),
                  ),
                ),
                CheckboxListTile(
                  value: state.alsoBlock,
                  onChanged: sending
                      ? null
                      : (value) =>
                            bloc.add(ReportAlsoBlockChanged(value ?? false)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    l10n.safetyReportAlsoBlock(name),
                    style: Styles.quicksand13,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                  child: GradientButton(
                    label: l10n.safetyReportSend,
                    icon: Icons.flag_outlined,
                    busy: sending,
                    onPressed: state.canSend ? _send : null,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The label of a report [category].
String reportCategoryLabel(AppText l10n, ReportCategory category) =>
    switch (category) {
      ReportCategory.spam => l10n.safetyReportCategorySpam,
      ReportCategory.harassment => l10n.safetyReportCategoryHarassment,
      ReportCategory.impersonation => l10n.safetyReportCategoryImpersonation,
      ReportCategory.inappropriateContent =>
        l10n.safetyReportCategoryInappropriateContent,
      ReportCategory.other => l10n.safetyReportCategoryOther,
      ReportCategory.minorInvolved => l10n.safetyReportCategoryMinorInvolved,
      ReportCategory.childExploitation =>
        l10n.safetyReportCategoryChildExploitation,
      ReportCategory.csam => l10n.safetyReportCategoryCsam,
      ReportCategory.groomingSolicitation => l10n.safetyReportCategoryGrooming,
      ReportCategory.seriousSafety => l10n.safetyReportCategorySeriousSafety,
      ReportCategory.offlineMeetingSolicitation =>
        l10n.safetyReportCategoryOfflineMeeting,
    };

/// Text for a failed safety request: a rate limit in the app's own words,
/// then the server's first field message, then its general message.
String safetyFailureText(AppText l10n, Failure failure) {
  if (failure.kind == FailureKind.rateLimited) return l10n.errorsRateLimited;
  for (final messages in failure.fieldErrors.values) {
    if (messages.isNotEmpty && messages.first.trim().isNotEmpty) {
      return messages.first;
    }
  }
  return l10n.failureMessage(failure);
}
