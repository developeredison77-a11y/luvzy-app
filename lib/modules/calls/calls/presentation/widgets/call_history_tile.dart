import 'package:flutter/material.dart';

import '../../../../../core/text/formats.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/glass/glass_icon_badge.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/call_record.dart';
import '../../../live_call/presentation/widgets/call_visuals.dart';

enum CallKind { incoming, outgoing, missed }

/// A finished call that was never answered is missed, whichever side placed
/// it: only girls receive calls, so a boy's missed calls are the outgoing
/// ones nobody picked up. Ringing or live calls keep their direction.
CallKind callKindOf(CallRecord call) {
  if (call.answeredAt == null && call.status.isTerminal) return CallKind.missed;
  return call.isIncoming ? CallKind.incoming : CallKind.outgoing;
}

/// When a call happened, for the log row: "Just now" (also up to two
/// minutes ahead, for clock skew), "12 min ago",
/// "2 hours ago" (under 3 hours), "Today, 7:30 PM", "Yesterday, 8:45 PM",
/// "Dec 5, 8:45 PM" this year, else "Dec 5, 2025".
String callTimeLabel(DateTime at, DateTime now) {
  final l10n = appText;
  final locale = l10n.localeName;
  final local = at.toLocal();
  final current = now.toLocal();
  final ago = current.difference(local);
  // Server and device clocks drift: a call stamped up to two minutes ahead
  // still reads as just now.
  if (ago > const Duration(minutes: -2) && ago < const Duration(hours: 3)) {
    if (ago < const Duration(minutes: 1)) return l10n.callsTimeJustNow;
    if (ago < const Duration(hours: 1)) {
      return l10n.callsTimeMinutesAgo(ago.inMinutes);
    }
    return l10n.callsTimeHoursAgo(ago.inHours);
  }
  final time = jmFormat(locale).format(local);
  final day = DateTime.utc(local.year, local.month, local.day);
  final today = DateTime.utc(current.year, current.month, current.day);
  final days = today.difference(day).inDays;
  if (days == 0) return l10n.callsTimeToday(time);
  if (days == 1) return l10n.callsTimeYesterday(time);
  if (local.year == current.year) {
    return '${mmmdFormat(locale).format(local)}, $time';
  }
  return yMMMdFormat(locale).format(local);
}

/// A talk time for the duration chip: "45s", "2m 15s" or "1h 5m".
String callDurationLabel(int seconds) {
  final l10n = appText;
  final safe = seconds < 0 ? 0 : seconds;
  if (safe < 60) return l10n.callsDurationSeconds(safe);
  if (safe < 3600) return l10n.callsDurationMinutes(safe ~/ 60, safe % 60);
  return l10n.callsDurationHours(safe ~/ 3600, (safe % 3600) ~/ 60);
}

/// One call in the log: a kind badge, the other member's name and when, the
/// talk time for answered calls, and a chevron that opens the details (kind,
/// outcome, coins).
/// Finished calls can be swiped away; live ones stay.
class CallHistoryTile extends StatelessWidget {
  const CallHistoryTile({
    required this.call,
    required this.onRemove,
    this.callTypes = const [],
    this.onCall,
    this.onReport,
    this.onBlock,
    this.now,
    super.key,
  });

  final CallRecord call;
  final VoidCallback onRemove;

  /// The call types offered for this member (audio first, then video). Empty
  /// or a null [onCall] hides every call action.
  final List<CallType> callTypes;

  /// Starts a call of the chosen type.
  final void Function(CallType type)? onCall;

  /// Report or block the other member from the details dialog. A null
  /// callback hides its action.
  final VoidCallback? onReport;
  final VoidCallback? onBlock;

  /// The clock for the relative time (tests pin it); defaults to now.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = appText;
    final kind = callKindOf(call);
    final name = callPeerName(context, call.peer.name);
    final at = call.createdAt;
    final when = at == null ? '' : callTimeLabel(at, now ?? DateTime.now());
    final title = name;
    final chip = call.answeredAt == null
        ? null
        : call.status.isTerminal
        ? callDurationLabel(call.durationSeconds)
        : l10n.callsSummaryInProgress;
    return Dismissible(
      key: ValueKey(call.id),
      direction: call.status.isTerminal
          ? DismissDirection.endToStart
          : DismissDirection.none,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsetsDirectional.only(end: 18),
        decoration: BoxDecoration(
          color: Palette.danger.withValues(alpha: .2),
          borderRadius: BorderRadius.circular(Glass.cardRadius),
          border: Border.all(color: Palette.danger.withValues(alpha: .4)),
        ),
        child: const Icon(Icons.delete_outline, color: Palette.danger),
      ),
      onDismissed: (_) => onRemove(),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 8, 14),
          onTap: () => _showDetails(context, name),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final inherited = DefaultTextStyle.of(context).style;
              final titleStyle = inherited.merge(
                Styles.quicksandDynamic(size: 16, weight: FontWeight.w700),
              );
              final whenStyle = inherited.merge(
                Styles.quicksandDynamic(
                  size: 13,
                  weight: FontWeight.w500,
                  color: colors.textMuted,
                ),
              );
              // The chip sits beside the text when both fit, else under
              // the time (narrow screens, large text) so nothing is cut.
              final scaler = MediaQuery.textScalerOf(context);
              final textWidth = [
                _textWidth(title, titleStyle, scaler),
                if (when.isNotEmpty) _textWidth(when, whenStyle, scaler),
              ].reduce((a, b) => a > b ? a : b);
              final chipWidth = chip == null
                  ? 0.0
                  : _DurationChip.width(chip, inherited, scaler) + _chipGap;
              final types = _types;
              final baseRoom =
                  constraints.maxWidth -
                  _KindBadge.size -
                  _badgeGap -
                  _chevronWidth;
              // Two buttons need the text column to keep a readable minimum
              // (scaled with the text); else they fold into one menu button.
              final pair =
                  types.length == 2 &&
                  baseRoom - 2 * _callAgainWidth >= scaler.scale(_minTextWidth);
              final buttons = types.isEmpty ? 0 : (pair ? 2 : 1);
              final room = baseRoom - buttons * _callAgainWidth;
              final inline = chip == null || textWidth + chipWidth <= room;
              final chipWidget = chip == null
                  ? null
                  : _DurationChip(label: chip, incoming: call.isIncoming);
              return Row(
                children: [
                  _KindBadge(kind: kind),
                  const SizedBox(width: _badgeGap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: titleStyle,
                        ),
                        if (when.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(when, style: whenStyle),
                        ],
                        if (!inline) ...[
                          const SizedBox(height: 6),
                          chipWidget!,
                        ],
                      ],
                    ),
                  ),
                  if (inline && chipWidget != null) ...[
                    const SizedBox(width: _chipGap),
                    chipWidget,
                  ],
                  if (types.isNotEmpty && pair)
                    for (final type in types)
                      _CallAgainButton(
                        type: type,
                        name: name,
                        onPressed: () => onCall!(type),
                      )
                  else if (types.length == 1)
                    _CallAgainButton(
                      type: types.single,
                      name: name,
                      onPressed: () => onCall!(types.single),
                    )
                  else if (types.length == 2)
                    _CallMenuButton(name: name, onSelected: onCall!),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: colors.textMuted,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static const _badgeGap = 12.0;
  static const _chipGap = 8.0;

  /// The chevron and the gap before it.
  static const _chevronWidth = 24.0;

  /// The call-again button: a full 48px tap target.
  static const _callAgainWidth = 48.0;

  /// The least width (before text scaling) the title column keeps when two
  /// call buttons share the row.
  static const _minTextWidth = 100.0;

  /// The offered types, audio first, empty when calling is off.
  List<CallType> get _types {
    if (onCall == null) return const [];
    return [
      for (final type in CallType.values)
        if (callTypes.contains(type)) type,
    ];
  }

  static double _textWidth(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  void _showDetails(BuildContext context, String name) {
    final l10n = appText;
    final when = _when(context);
    final types = _types;
    // One tap only: the dialog closes before the sheet opens.
    var chosen = false;
    void choose(BuildContext dialogContext, VoidCallback action) {
      if (chosen) return;
      chosen = true;
      Navigator.pop(dialogContext);
      action();
    }

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              [
                _kindLine(context),
                _coins(context),
                if (when.isNotEmpty) when,
              ].join('\n'),
            ),
            for (final type in types) ...[
              const SizedBox(height: 12),
              AppOutlineButton(
                key: ValueKey('call-details-${type.name}'),
                label: _typeLabel(type),
                icon: _typeIcon(type),
                onPressed: () {
                  Navigator.pop(dialogContext);
                  onCall!(type);
                },
              ),
            ],
            if (onReport != null || onBlock != null) ...[
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  if (onReport != null)
                    TextButton.icon(
                      key: const ValueKey('call-details-report'),
                      onPressed: () => choose(dialogContext, onReport!),
                      icon: const Icon(Icons.flag_outlined, size: 18),
                      label: Text(l10n.callsReportAction),
                    ),
                  if (onBlock != null)
                    TextButton.icon(
                      key: const ValueKey('call-details-block'),
                      onPressed: () => choose(dialogContext, onBlock!),
                      icon: const Icon(Icons.block, size: 18),
                      label: Text(l10n.callsBlockAction),
                    ),
                ],
              ),
            ],
          ],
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
    return '${mmmdFormat(locale).format(at)} · '
        '${jmFormat(locale).format(at)}';
  }
}

String _typeLabel(CallType type) => type == CallType.video
    ? appText.callsSummaryTypeVideo
    : appText.callsSummaryTypeAudio;

IconData _typeIcon(CallType type) =>
    type == CallType.video ? Icons.videocam_rounded : Icons.call_outlined;

/// The 36px violet disc inside a 48px tap target.
class _CallDisc extends StatelessWidget {
  const _CallDisc({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => SkeletonBone(
    child: Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Palette.violet.withValues(alpha: .18),
      ),
      child: Icon(icon, size: 20, color: Palette.violet),
    ),
  );
}

/// The round call-again button for one type: a 36px visual in a 48px tap
/// target.
class _CallAgainButton extends StatelessWidget {
  const _CallAgainButton({
    required this.type,
    required this.name,
    required this.onPressed,
  });

  final CallType type;
  final String name;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return IconButton(
      key: ValueKey('call-again-${type.name}'),
      onPressed: onPressed,
      tooltip: type == CallType.video
          ? l10n.callsCallAgainVideo(name)
          : l10n.callsCallAgainAudio(name),
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      padding: EdgeInsets.zero,
      icon: _CallDisc(icon: _typeIcon(type)),
    );
  }
}

/// One round call button that opens an anchored menu with both call types,
/// for rows too narrow for two buttons.
class _CallMenuButton extends StatelessWidget {
  const _CallMenuButton({required this.name, required this.onSelected});

  final String name;
  final void Function(CallType type) onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<CallType>(
    key: const ValueKey('call-again-menu'),
    tooltip: appText.callsCallMenuTooltip(name),
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints(minWidth: 180),
    icon: const _CallDisc(icon: Icons.call_outlined),
    onSelected: onSelected,
    itemBuilder: (context) => [
      for (final type in CallType.values)
        PopupMenuItem<CallType>(
          key: ValueKey('call-menu-${type.name}'),
          value: type,
          child: Row(
            children: [
              Icon(_typeIcon(type), size: 20, color: Palette.violet),
              const SizedBox(width: 12),
              Flexible(child: Text(_typeLabel(type))),
            ],
          ),
        ),
    ],
  );
}

/// The round call-kind badge: violet for answered calls, red for missed.
class _KindBadge extends StatelessWidget {
  const _KindBadge({required this.kind});

  final CallKind kind;

  static const size = 44.0;

  @override
  Widget build(BuildContext context) {
    final tint = kind == CallKind.missed ? Palette.danger : Palette.violet;
    // A skeleton draws a plain disc: the badge's soft shadow cannot be united
    // into a bone.
    if (inPageSkeleton(context)) {
      return SkeletonBone(
        child: SizedBox.square(
          dimension: size,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tint.withValues(alpha: .14),
            ),
          ),
        ),
      );
    }
    return GlassIconBadge(
      icon: switch (kind) {
        CallKind.incoming => Icons.phone_callback_rounded,
        CallKind.outgoing => Icons.phone_forwarded_rounded,
        CallKind.missed => Icons.phone_missed_rounded,
      },
      color: tint,
      size: size,
    );
  }
}

/// The talk-time pill: green for calls received, slate blue for calls made.
class _DurationChip extends StatelessWidget {
  const _DurationChip({required this.label, required this.incoming});

  final String label;
  final bool incoming;

  static TextStyle _style(Color color) =>
      Styles.quicksandDynamic(size: 12, weight: FontWeight.w700, color: color);

  /// The chip's laid-out width for [label] at [scaler].
  static double width(String label, TextStyle inherited, TextScaler scaler) =>
      CallHistoryTile._textWidth(
        label,
        inherited.merge(_style(Palette.white)),
        scaler,
      ) +
      _iconSize +
      _iconGap +
      _padding * 2;

  static const _iconSize = 13.0;
  static const _iconGap = 4.0;
  static const _padding = 9.0;

  @override
  Widget build(BuildContext context) {
    final tint = incoming ? Palette.good : AppColors.of(context).textMuted;
    final fill = incoming
        ? Palette.good.withValues(alpha: .16)
        : const Color(0xFF6366F1).withValues(alpha: .2);
    return SkeletonBone(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: _padding, vertical: 5),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.schedule_rounded, size: _iconSize, color: tint),
            const SizedBox(width: _iconGap),
            Text(
              label,
              maxLines: 1,
              style: DefaultTextStyle.of(context).style.merge(_style(tint)),
            ),
          ],
        ),
      ),
    );
  }
}
