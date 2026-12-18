import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/edited_fields.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/rating_stars.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../calls/presentation/widgets/call_history_tile.dart'
    show callDurationLabel;
import '../../../calls/presentation/widgets/call_peer_safety.dart';
import '../../../../safety/safety_module.dart';
import '../../../domain/entities/call_record.dart';
import '../../../live_call/presentation/widgets/call_messages.dart';
import '../../../live_call/presentation/widgets/call_visuals.dart';
import '../bloc/call_summary_bloc.dart';
import '../bloc/call_summary_event.dart';
import '../bloc/call_summary_state.dart';

/// Longest comment the server accepts.
const callRatingCommentMax = 300;

/// What is left of an answered call: who it was with, the end reason, the
/// server's talk time and coins, and (for the caller) the rating prompt with
/// a Skip. [onDone] closes the screen.
class CallSummaryView extends StatefulWidget {
  const CallSummaryView({
    required this.state,
    required this.onDone,
    this.reportSheet = SafetySheets.report,
    this.blockSheet = SafetySheets.block,
    super.key,
  });

  final CallSummaryShown state;
  final VoidCallback onDone;

  /// The report and block sheets (tests pass fakes).
  final CallReportSheet reportSheet;
  final CallBlockSheet blockSheet;

  @override
  State<CallSummaryView> createState() => _CallSummaryViewState();
}

class _CallSummaryViewState extends State<CallSummaryView> {
  final _comment = TextEditingController();
  final _fields = EditedFields();

  /// A report or block sheet is open: ignores further taps.
  bool _safetyOpen = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  CallSummaryShown get _state => widget.state;
  bool get _refreshing => _state is CallSummaryRefreshing;
  bool get _busy => _state is CallSummarySubmitting;

  /// The caller's rating prompt shows once the server says it is open.
  bool get _promptOpen =>
      !_refreshing && _state is! CallSummaryFinished && _state.canRate;

  Future<void> _safety(Future<void> Function() open) async {
    if (_safetyOpen) return;
    setState(() => _safetyOpen = true);
    try {
      await open();
    } finally {
      if (mounted) setState(() => _safetyOpen = false);
    }
  }

  void _send() {
    setState(_fields.reset);
    context.read<CallSummaryBloc>().add(
      CallSummaryRatingSubmitted(_comment.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final call = _state.call;
    final name = callPeerName(context, call.peer.name);
    final reasonText = l10n.callEndMessage(_state.reason, call);
    return Scaffold(
      backgroundColor: Palette.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              AppDimens.pagePadding,
              24,
              AppDimens.pagePadding,
              24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Eyebrow(l10n.callsSummaryEyebrow)),
                  const SizedBox(height: 16),
                  Center(
                    child: MemberAvatar(
                      name: name,
                      photoUrl: call.peer.photo,
                      size: 96,
                      border: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Semantics(
                    header: true,
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      style: Styles.quicksand22Bold.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    call.isVideo
                        ? l10n.callsSummaryTypeVideo
                        : l10n.callsSummaryTypeAudio,
                    textAlign: TextAlign.center,
                    style: Styles.quicksand13.copyWith(color: colors.textMuted),
                  ),
                  const SizedBox(height: 14),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      reasonText ?? l10n.callsSummaryHeading,
                      key: const ValueKey('call-summary-reason'),
                      textAlign: TextAlign.center,
                      style: Styles.quicksand15SemiBold.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _stats(context, call),
                  if (_refreshing && !call.isIncoming) ...[
                    const SizedBox(height: 14),
                    // The rating card as it will look, painted as bones.
                    PageSkeleton(child: _rating(context, name)),
                  ],
                  if (_promptOpen) ...[
                    const SizedBox(height: 14),
                    _rating(context, name),
                  ] else if (!_refreshing || call.isIncoming) ...[
                    const SizedBox(height: 18),
                    GradientButton(
                      key: const ValueKey('call-summary-done'),
                      label: l10n.callsSummaryDone,
                      onPressed: widget.onDone,
                    ),
                  ],
                  if (!_refreshing && canReportCallPeer(call)) ...[
                    const SizedBox(height: 4),
                    _safetyActions(context, call),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Report and block the other member, as quiet text actions under Done.
  Widget _safetyActions(BuildContext context, CallRecord call) {
    final l10n = appText;
    final style = TextButton.styleFrom(
      minimumSize: const Size(0, AppDimens.minTapTarget),
      foregroundColor: AppColors.of(context).textMuted,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TextButton.icon(
          key: const ValueKey('call-summary-report'),
          style: style,
          onPressed: _safetyOpen || _busy
              ? null
              : () => _safety(
                  () =>
                      reportCallPeer(context, call, sheet: widget.reportSheet),
                ),
          icon: const Icon(Icons.flag_outlined, size: 18),
          label: Text(l10n.callsReportAction),
        ),
        const SizedBox(width: 8),
        TextButton.icon(
          key: const ValueKey('call-summary-block'),
          style: style,
          onPressed: _safetyOpen || _busy
              ? null
              : () => _safety(
                  () => blockCallPeer(context, call, sheet: widget.blockSheet),
                ),
          icon: const Icon(Icons.block, size: 18),
          label: Text(l10n.callsBlockAction),
        ),
      ],
    );
  }

  /// The server's talk time: its own duration, else answer to end.
  int? _talkSeconds(CallRecord call) {
    if (call.durationSeconds > 0) return call.durationSeconds;
    final answered = call.answeredAt;
    final ended = call.endedAt;
    if (answered == null || ended == null) return null;
    final seconds = ended.difference(answered).inSeconds;
    return seconds > 0 ? seconds : null;
  }

  Widget _stats(BuildContext context, CallRecord call) {
    final l10n = appText;
    final seconds = _talkSeconds(call);
    final rows = <(String, String?)>[
      (
        l10n.callsSummaryDurationLabel,
        seconds == null ? '—' : callDurationLabel(seconds),
      ),
      if (call.isIncoming) ...[
        if (call.earningsTotalAmount ?? call.earningsAmount case final amount?)
          (l10n.callsSummaryEarnedLabel, l10n.callsCoinsEarned(amount)),
      ] else if (!call.isBillable)
        (l10n.callsSummarySpentLabel, l10n.callsCoinsFree)
      else ...[
        (
          l10n.callsSummarySpentLabel,
          l10n.callsSummaryCoinsValue(call.coinsCharged),
        ),
        if (call.billedMinutes > 0)
          (
            l10n.callsSummaryBilledLabel,
            l10n.callsSummaryBilledValue(call.billedMinutes),
          ),
        if ((call.gifts?.coinsSent ?? 0) > 0)
          (
            l10n.callsSummaryGiftsSentLabel,
            l10n.callsSummaryCoinsValue(call.gifts!.coinsSent),
          ),
      ],
    ];
    final colors = AppColors.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: colors.divider),
            _StatRow(label: rows[i].$1, value: _refreshing ? null : rows[i].$2),
          ],
        ],
      ),
    );
  }

  Widget _rating(BuildContext context, String name) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final state = _state;
    final stars = switch (state) {
      CallSummaryReady(:final stars) => stars,
      CallSummarySubmitting(:final stars) => stars,
      _ => 0,
    };
    final failure = state is CallSummaryReady ? state.failure : null;
    final fieldError = failure?.kind == FailureKind.validation
        ? failure!.fieldError('comment') ??
              failure.fieldError('stars') ??
              l10n.failureMessage(failure)
        : null;
    // The member editing the comment drops a message that was about it.
    final commentError = failure?.fieldError('comment') != null
        ? _fields.visible('comment', fieldError)
        : fieldError;
    final submitting = state is CallSummarySubmitting && !state.skipping;
    final skipping = state is CallSummarySubmitting && state.skipping;
    final bloc = _refreshing ? null : context.read<CallSummaryBloc>();
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.callsRatingTitle(name),
              textAlign: TextAlign.center,
              style: Styles.quicksand16Bold.copyWith(color: colors.textPrimary),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.callsRatingHint,
            textAlign: TextAlign.center,
            style: Styles.quicksand12.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 8),
          RatingStarsInput(
            value: stars,
            onChanged: _busy
                ? null
                : (value) => bloc?.add(CallSummaryStarsChosen(value)),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('call-rating-comment'),
            controller: _comment,
            enabled: !_busy,
            minLines: 2,
            maxLines: 4,
            maxLength: callRatingCommentMax,
            inputFormatters: [_CodePointLimit(callRatingCommentMax)],
            textInputAction: TextInputAction.newline,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) {
              if (_fields.edited('comment')) setState(() {});
            },
            decoration: InputDecoration(
              labelText: l10n.callsRatingCommentLabel,
              errorText: commentError,
              errorMaxLines: 3,
            ),
          ),
          const SizedBox(height: 8),
          SkeletonBone(
            child: GradientButton(
              key: const ValueKey('call-rating-submit'),
              label: l10n.callsRatingSubmit,
              busy: submitting,
              onPressed: stars < 1 || _busy ? null : _send,
            ),
          ),
          const SizedBox(height: 4),
          TextButton(
            key: const ValueKey('call-rating-skip'),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, AppDimens.minTapTarget),
              foregroundColor: colors.textMuted,
            ),
            onPressed: _busy
                ? null
                : () => bloc?.add(const CallSummarySkipRequested()),
            child: skipping
                ? Text('${l10n.callsRatingSkip}…')
                : Text(l10n.callsRatingSkip),
          ),
        ],
      ),
    );
  }
}

/// One label and value line; a null [value] shows a typical value as a bone.
class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final value = this.value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Styles.quicksand14.copyWith(color: colors.textMuted),
            ),
          ),
          const SizedBox(width: 12),
          if (value == null)
            // The value is not known yet: a typical one, painted as a bone.
            PageSkeleton(
              child: Text(
                '2m 15s',
                style: Styles.quicksand14Bold.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            )
          else
            Text(
              value,
              textAlign: TextAlign.end,
              style: Styles.quicksand14Bold.copyWith(color: colors.textPrimary),
            ),
        ],
      ),
    );
  }
}

/// Keeps a text within [max] Unicode code points, which is how the server
/// counts the comment (an emoji made of several code points counts for each).
class _CodePointLimit extends TextInputFormatter {
  const _CodePointLimit(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.text.runes.length <= max ? newValue : oldValue;
}
