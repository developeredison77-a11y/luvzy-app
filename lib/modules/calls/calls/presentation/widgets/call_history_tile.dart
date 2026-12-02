import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/call_record.dart';
import '../../../live_call/presentation/widgets/call_visuals.dart';

enum CallKind { incoming, outgoing, missed }

/// An incoming call that was never answered is missed.
CallKind callKindOf(CallRecord call) {
  if (call.isIncoming && call.answeredAt == null) return CallKind.missed;
  return call.isIncoming ? CallKind.incoming : CallKind.outgoing;
}

/// One call in the log. Finished calls can be swiped away; live ones stay.
class CallHistoryTile extends StatelessWidget {
  const CallHistoryTile({
    required this.call,
    required this.onRemove,
    super.key,
  });

  final CallRecord call;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final kind = callKindOf(call);
    final name = callPeerName(context, call.peer.name);
    final muted = Styles.quicksand11.copyWith(color: colors.textMuted);
    return Dismissible(
      key: ValueKey(call.id),
      direction: call.status.isTerminal
          ? DismissDirection.endToStart
          : DismissDirection.none,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsetsDirectional.only(end: 18),
        decoration: BoxDecoration(
          color: Palette.danger.withValues(alpha: .2),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.delete_outline, color: Palette.danger),
      ),
      onDismissed: (_) => onRemove(),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(
          onTap: () => _showDetails(context, name),
          child: Row(
            children: [
              Icon(
                switch (kind) {
                  CallKind.incoming => Icons.call_received,
                  CallKind.missed => Icons.phone_missed,
                  CallKind.outgoing => Icons.call_made,
                },
                color: kind == CallKind.missed
                    ? Palette.danger
                    : Palette.violet,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: Styles.quicksandDynamic(weight: FontWeight.w700),
                    ),
                    Text(_kindLine(context), style: muted),
                  ],
                ),
              ),
              Text(_coins(context), style: muted),
            ],
          ),
        ),
      ),
    );
  }

  void _showDetails(BuildContext context, String name) {
    final when = _when(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(name),
        content: Text(
          [
            _kindLine(context),
            _coins(context),
            if (when.isNotEmpty) when,
          ].join('\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(appText.commonActionClose),
          ),
        ],
      ),
    );
  }

  /// "incoming · 2 min": the call kind and its outcome or duration.
  String _kindLine(BuildContext context) {
    final l10n = appText;
    final kind = switch (callKindOf(call)) {
      CallKind.incoming => l10n.callsKindIncoming,
      CallKind.outgoing => l10n.callsKindOutgoing,
      CallKind.missed => l10n.callsKindMissed,
    };
    return l10n.callsHistoryLine(kind, _summary(l10n));
  }

  String _summary(AppText l10n) {
    if (call.answeredAt == null) {
      return switch (call.status) {
        CallStatus.rejected => l10n.callsSummaryDeclined,
        CallStatus.cancelled => l10n.callsSummaryCancelled,
        CallStatus.ringing || CallStatus.ongoing => l10n.callsSummaryInProgress,
        CallStatus.failed => l10n.callsSummaryNotConnected,
        _ => l10n.callsSummaryNoAnswer,
      };
    }
    final seconds = call.durationSeconds;
    return seconds < 60
        ? l10n.callsSummarySeconds(seconds)
        : l10n.callsSummaryMinutes((seconds / 60).ceil());
  }

  /// Coins charged (caller), earned (host), free, or a dash.
  String _coins(BuildContext context) {
    final l10n = appText;
    if (call.isIncoming) {
      final earnings = call.earningsAmount;
      return earnings == null ? '—' : l10n.callsCoinsEarned(earnings);
    }
    if (!call.isBillable) {
      return call.answeredAt == null ? '—' : l10n.callsCoinsFree;
    }
    return call.coinsCharged == 0
        ? '—'
        : l10n.callsCoinsCharged(call.coinsCharged);
  }

  String _when(BuildContext context) {
    final at = call.createdAt?.toLocal();
    if (at == null) return '';
    final locale = appText.localeName;
    return '${DateFormat.MMMd(locale).format(at)} · '
        '${DateFormat.jm(locale).format(at)}';
  }
}
