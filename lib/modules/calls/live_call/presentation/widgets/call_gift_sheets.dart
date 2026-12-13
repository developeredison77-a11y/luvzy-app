import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/call_gift.dart';
import '../bloc/active_call_bloc.dart';
import '../bloc/active_call_event.dart';
import '../bloc/active_call_state.dart';
import 'call_visuals.dart';
import 'live_call_sections.dart' show callSecondaryText;

/// `m:ss` for a countdown.
String giftClock(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  return '${safe ~/ 60}:${(safe % 60).toString().padLeft(2, '0')}';
}

/// Opens the sheet where the caller sends a gift. With [requestId] it is the
/// "Change amount" sheet of an incoming request: [requestedCoins] (capped to
/// what he can send) is prefilled and the amount is sent as an accept.
Future<void> showGiftSendSheet(
  BuildContext context, {
  required String peerName,
  int? requestId,
  int? requestedCoins,
}) => _showGiftSheet(
  context,
  GiftSendSheet(
    peerName: peerName,
    requestId: requestId,
    requestedCoins: requestedCoins,
  ),
);

/// Opens the sheet where the callee asks for a gift.
Future<void> showGiftRequestSheet(
  BuildContext context, {
  required String peerName,
}) => _showGiftSheet(context, GiftRequestSheet(peerName: peerName));

Future<void> _showGiftSheet(BuildContext context, Widget sheet) {
  final bloc = context.read<ActiveCallBloc>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Glass.sheetFill,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(Glass.sheetRadius),
      ),
      side: BorderSide(color: Glass.border),
    ),
    builder: (context) =>
        BlocProvider<ActiveCallBloc>.value(value: bloc, child: sheet),
  );
}

/// The caller picks how many coins to send. See [showGiftSendSheet].
class GiftSendSheet extends StatelessWidget {
  const GiftSendSheet({
    required this.peerName,
    this.requestId,
    this.requestedCoins,
    super.key,
  });

  final String peerName;
  final int? requestId;
  final int? requestedCoins;

  @override
  Widget build(BuildContext context) => _GiftSheet(
    mode: requestId == null ? _GiftMode.send : _GiftMode.change,
    peerName: peerName,
    requestId: requestId,
    requestedCoins: requestedCoins,
  );
}

/// The callee picks how many coins to ask for.
class GiftRequestSheet extends StatelessWidget {
  const GiftRequestSheet({required this.peerName, super.key});

  final String peerName;

  @override
  Widget build(BuildContext context) =>
      _GiftSheet(mode: _GiftMode.ask, peerName: peerName);
}

enum _GiftMode { send, change, ask }

class _GiftSheet extends StatefulWidget {
  const _GiftSheet({
    required this.mode,
    required this.peerName,
    this.requestId,
    this.requestedCoins,
  });

  final _GiftMode mode;
  final String peerName;
  final int? requestId;
  final int? requestedCoins;

  @override
  State<_GiftSheet> createState() => _GiftSheetState();
}

class _GiftSheetState extends State<_GiftSheet> {
  final _controller = TextEditingController();

  // The failure number this sheet has already shown or outdated by an edit;
  // a newer one is the server's answer to the amount just submitted.
  int _seenFailureSeq = 0;

  // The sheet pops itself once. A second pop during the exit animation would
  // reach the call screen, whose back handler hangs up.
  bool _closing = false;

  void _close(BuildContext context) {
    if (_closing || ModalRoute.of(context)?.isCurrent != true) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  void initState() {
    super.initState();
    final state = context.read<ActiveCallBloc>().state;
    if (state is ActiveCallLive) _seenFailureSeq = state.gift.failureSeq;
    final requested = widget.requestedCoins;
    if (widget.mode == _GiftMode.change &&
        requested != null &&
        state is ActiveCallLive) {
      final options = state.gift.options;
      final max = options?.maxSendable ?? requested;
      final min = options?.minCoins ?? 0;
      final prefill = math.min(requested, max);
      if (prefill >= min && prefill > 0) _controller.text = '$prefill';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? get _value => int.tryParse(_controller.text);

  void _dismissServerError() {
    final state = context.read<ActiveCallBloc>().state;
    if (state is ActiveCallLive) _seenFailureSeq = state.gift.failureSeq;
  }

  void _submit(int coins) {
    final bloc = context.read<ActiveCallBloc>();
    switch (widget.mode) {
      case _GiftMode.send:
        bloc.add(CallGiftSendRequested(coins));
      case _GiftMode.change:
        bloc.add(CallGiftRequestAccepted(widget.requestId!, coins: coins));
      case _GiftMode.ask:
        bloc.add(CallGiftRequestSubmitted(coins));
    }
  }

  void _pick(int coins) => setState(() {
    _dismissServerError();
    _controller.text = '$coins';
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
  });

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<ActiveCallBloc, ActiveCallState>(
        // Closes after a successful action (busy ends without a new failure)
        // and when the sheet no longer applies (call over, request gone).
        listenWhen: (previous, next) {
          if (next is! ActiveCallLive || next.gift.options == null) return true;
          if (widget.mode == _GiftMode.change &&
              next.gift.request == null &&
              !next.gift.isBusy) {
            return true;
          }
          if (previous is! ActiveCallLive) return false;
          // The gift went through, seen as the answer or, after a lost
          // answer, as a refresh: either way there is nothing left to send.
          if (widget.mode != _GiftMode.ask &&
              next.gift.notice == CallGiftNotice.sent &&
              next.gift.noticeSeq != previous.gift.noticeSeq) {
            return true;
          }
          return previous.gift.isBusy &&
              !next.gift.isBusy &&
              previous.gift.failureSeq == next.gift.failureSeq;
        },
        listener: (context, state) => _close(context),
        builder: (context, state) {
          if (state is! ActiveCallLive || state.gift.options == null) {
            return const SizedBox(height: 120);
          }
          return _body(context, state);
        },
      );

  Widget _body(BuildContext context, ActiveCallLive live) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final options = live.gift.options!;
    final mode = widget.mode;
    final ask = mode == _GiftMode.ask;
    final busy = live.gift.isBusy;
    final min = options.minCoins;
    final max = ask ? options.maxCoins : options.maxSendable;
    final open = ask ? options.canRequest : options.canSend;
    final capReached = !ask && _giftCapReached(options);
    final capText = ask ? null : _giftCapText(options);
    final name = callPeerName(context, widget.peerName);
    final value = _value;
    final text = _controller.text;
    // Every amount is capped by the admin's manual maximum, packages too.
    final manualMax = options.manualMax;
    final packages = [
      for (final coins in options.packages)
        if (coins <= manualMax) coins,
    ];
    final customMax = math.min(max, manualMax);
    final withinRange =
        open &&
        !capReached &&
        max >= min &&
        value != null &&
        value >= min &&
        value <= max &&
        value <= manualMax;
    final serverMessage = live.gift.failureSeq != _seenFailureSeq && !busy
        ? (live.gift.failureMessage?.trim().isNotEmpty ?? false
              ? live.gift.failureMessage!
              : l10n.callsGiftFailed)
        : null;
    String? error;
    if (open && !capReached && text.isNotEmpty && !withinRange) {
      error = value == null || value < min
          ? l10n.callsGiftErrorMin(min)
          : (value > manualMax
                ? l10n.callsGiftErrorManualMax(manualMax)
                : ask
                ? l10n.callsGiftErrorMaxAsk(max)
                : (capText ?? l10n.callsGiftErrorMax(max)));
    }
    if (error == null && open && !capReached) error = serverMessage;
    final String? helper = !open
        ? null
        : (capText ??
              (manualMax < max
                  ? l10n.callsGiftManualMaxHelper(customMax)
                  : (ask
                        ? l10n.callsGiftRangeHelperAsk(min, max)
                        : l10n.callsGiftRangeHelper(min, max))));
    final muted = Styles.quicksand12.copyWith(color: colors.textMuted);
    final String title;
    final String subtitle;
    switch (mode) {
      case _GiftMode.send:
        title = l10n.callsGiftSendTitle;
        subtitle = l10n.callsGiftSendSubtitle(name);
      case _GiftMode.change:
        title = l10n.callsGiftChangeTitle;
        subtitle = l10n.callsGiftChangeSubtitle(name);
      case _GiftMode.ask:
        title = l10n.callsGiftAskTitle;
        subtitle = l10n.callsGiftAskSubtitle(name);
    }
    final String action = withinRange
        ? (ask
              ? l10n.callsGiftAskAction(value)
              : l10n.callsGiftSendAction(value))
        : (ask ? l10n.callsGiftAskActionEmpty : l10n.callsGiftSendActionEmpty);
    final now = context.read<ActiveCallBloc>().clock;
    final rate = live.call?.rateCoinsPerMinute ?? 0;
    final minutes = !ask && withinRange
        ? _minutesAfter(live, value, rate)
        : null;
    final balance = live.balance;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: Styles.quicksandDynamic(
                    size: 22,
                    weight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(subtitle, style: muted),
              if (!ask && balance != null) ...[
                const SizedBox(height: 10),
                Text(
                  l10n.callsGiftBalance(balance),
                  style: Styles.quicksandDynamic(
                    size: 14,
                    weight: FontWeight.w700,
                    color: Palette.gold,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (!open &&
                  ask &&
                  _cooldownLeft(live.gift, options, now) != null)
                _CooldownNote(until: options.cooldownUntil!, now: now)
              else if (!open)
                _UnavailableNote(
                  text: ask
                      ? _askUnavailable(live.gift, options)
                      : giftLimitReason(options),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final coins in packages)
                      _AmountChip(
                        coins: coins,
                        selected: value == coins,
                        enabled:
                            !busy &&
                            !capReached &&
                            coins >= min &&
                            coins <= max,
                        note: ask || coins <= max
                            ? _ChipNote.none
                            : (_giftCapRemaining(options) != null
                                  ? _ChipNote.overLimit
                                  : _ChipNote.needsMore),
                        onTap: () => _pick(coins),
                      ),
                  ],
                ),
              const SizedBox(height: 14),
              TextField(
                key: const ValueKey('gift-amount'),
                controller: _controller,
                enabled: open && !capReached && !busy,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(7),
                ],
                decoration: InputDecoration(
                  labelText: l10n.callsGiftCustomLabel,
                  helperText: helper,
                  helperMaxLines: 2,
                  errorText: error,
                  errorMaxLines: 2,
                ),
                onChanged: (_) => setState(_dismissServerError),
                onSubmitted: (_) {
                  if (withinRange && !busy) _submit(value);
                },
              ),
              if (minutes != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.schedule, size: 16, color: Palette.violet),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.callsGiftTimePreview(minutes),
                        style: muted,
                      ),
                    ),
                  ],
                ),
              ],
              if (!ask && options.reserveCoins > 0) ...[
                const SizedBox(height: 6),
                Text(
                  l10n.callsGiftKeepReserve(options.reserveCoins),
                  style: muted,
                ),
              ],
              const SizedBox(height: 16),
              GradientButton(
                label: action,
                icon: Icons.card_giftcard,
                busy: busy,
                onPressed: withinRange ? () => _submit(value) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Seconds until she may ask again, or null with no cooldown running.
  static int? _cooldownLeft(
    CallGiftPanel gift,
    CallGiftOptions options,
    DateTime Function() now,
  ) {
    final until = options.cooldownUntil;
    if (gift.request != null || until == null) return null;
    final left = _secondsLeft(until, now());
    return left > 0 ? left : null;
  }

  String _askUnavailable(CallGiftPanel gift, CallGiftOptions options) {
    final l10n = appText;
    if (gift.request != null) return l10n.callsGiftUnavailableWaiting;
    if (options.cooldownUntil != null) return l10n.callsGiftUnavailableCooldown;
    return l10n.callsGiftUnavailable;
  }

  /// Display-only: call time left once [coins] are gone. Null when the
  /// server gave nothing to work from.
  static int? _minutesAfter(ActiveCallLive live, int coins, int rate) {
    if (rate <= 0) return null;
    final talk = live.talkSecondsRemaining;
    final balance = live.balance;
    int? seconds;
    if (talk != null && balance != null) {
      // Whole minutes the balance pays, before and after (as the server
      // counts them).
      seconds = talk - (balance ~/ rate - (balance - coins) ~/ rate) * 60;
    } else if (talk != null) {
      seconds = talk - (coins ~/ rate) * 60;
    } else {
      final left = live.secondsRemaining;
      if (left != null && balance != null) {
        seconds = left + ((balance - coins) ~/ rate) * 60;
      }
    }
    if (seconds == null) return null;
    return (math.max(0, seconds) / 60).round();
  }
}

/// Coins left under the cap that sets the send limit, or null when no cap
/// does (or an older server sent none).
int? _giftCapRemaining(CallGiftOptions options) => switch (options.limit) {
  CallGiftLimit.dailyCap => options.dailyRemaining ?? options.maxSendable,
  CallGiftLimit.pairCap => options.pairRemaining ?? options.maxSendable,
  _ => null,
};

/// A cap leaves less than the smallest gift.
bool _giftCapReached(CallGiftOptions options) {
  final left = _giftCapRemaining(options);
  return left != null && left < options.minCoins;
}

/// When the daily caps reset, in the device's local time and 12/24h setting;
/// "midnight (IST)" when an older server sent no time.
String giftResetsAt(DateTime? at) {
  if (at == null) return appText.callsGiftResetsMidnightIst;
  final local = at.toLocal();
  final use24 =
      WidgetsBinding.instance.platformDispatcher.alwaysUse24HourFormat;
  final format = use24
      ? DateFormat.Hm(appText.localeName)
      : DateFormat.jm(appText.localeName);
  return format.format(local);
}

/// Why the caller cannot send now, named by the server's `limit`. One text
/// for the call screen toast, the send sheet and the request card.
String giftLimitReason(CallGiftOptions options) {
  final l10n = appText;
  return _giftCapText(options) ??
      switch (options.limit) {
        CallGiftLimit.paused => l10n.callsGiftUnavailable,
        _ => l10n.callsGiftUnavailableNoCoins,
      };
}

/// The cap-specific message, or null so the caller keeps its usual text.
String? _giftCapText(CallGiftOptions options) {
  final left = _giftCapRemaining(options);
  if (left == null) return null;
  final l10n = appText;
  final reached = left < options.minCoins;
  return switch (options.limit) {
    CallGiftLimit.dailyCap =>
      reached
          ? l10n.callsGiftDailyCapReached(giftResetsAt(options.resetsAt))
          : l10n.callsGiftDailyCapLeft(left),
    CallGiftLimit.pairCap =>
      reached
          ? l10n.callsGiftPairCapReached(giftResetsAt(options.resetsAt))
          : l10n.callsGiftPairCapLeft(left),
    _ => null,
  };
}

class _UnavailableNote extends StatelessWidget {
  const _UnavailableNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Palette.gold.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Palette.gold.withValues(alpha: 0.4)),
    ),
    child: Text(
      text,
      style: Styles.quicksandDynamic(size: 13, weight: FontWeight.w600),
    ),
  );
}

/// Whole seconds until [until], rounded up; 0 once it has passed.
int _secondsLeft(DateTime until, DateTime now) {
  final ms = until.difference(now).inMilliseconds;
  return ms <= 0 ? 0 : (ms / 1000).ceil();
}

/// "You can ask again in Ns", ticking once a second.
class _CooldownNote extends StatefulWidget {
  const _CooldownNote({required this.until, required this.now});

  final DateTime until;
  final DateTime Function() now;

  @override
  State<_CooldownNote> createState() => _CooldownNoteState();
}

class _CooldownNoteState extends State<_CooldownNote> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = _secondsLeft(widget.until, widget.now());
    // At zero the server is asked again; until its answer, say so.
    return _UnavailableNote(
      text: left < 1
          ? appText.callsGiftUnavailableCooldown
          : appText.callsGiftCooldown(left),
    );
  }
}

/// The small caption under a disabled chip: the balance is short, or a cap
/// is in the way.
enum _ChipNote { none, needsMore, overLimit }

class _AmountChip extends StatelessWidget {
  const _AmountChip({
    required this.coins,
    required this.selected,
    required this.enabled,
    required this.note,
    required this.onTap,
  });

  final int coins;
  final bool selected;
  final bool enabled;
  final _ChipNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      excludeSemantics: true,
      label: switch (note) {
        _ChipNote.needsMore => l10n.callsGiftChipSemanticDisabled(coins),
        _ChipNote.overLimit => l10n.callsGiftChipSemanticOverLimit(coins),
        _ChipNote.none => l10n.callsGiftChipSemantic(coins),
      },
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(16),
            child: Ink(
              decoration: BoxDecoration(
                gradient: selected ? Palette.gradient : null,
                color: selected ? null : Glass.pillFill,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected ? Colors.transparent : Glass.fieldBorder,
                ),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 88, minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$coins',
                        style: Styles.quicksandDynamic(
                          size: 16,
                          weight: FontWeight.w800,
                          color: selected ? Palette.white : colors.textPrimary,
                        ),
                      ),
                      if (note != _ChipNote.none)
                        Text(
                          note == _ChipNote.overLimit
                              ? l10n.callsGiftChipOverLimit
                              : l10n.callsGiftChipNeedMore,
                          style: Styles.quicksandDynamic(
                            size: 10,
                            color: colors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Counts down from [seconds] once a second and builds [builder] with the
/// `m:ss` text. Excluded from semantics: it must not be announced each tick.
class _GiftCountdown extends StatefulWidget {
  const _GiftCountdown({
    required this.seconds,
    required this.builder,
    super.key,
  });

  final int seconds;
  final Widget Function(String time) builder;

  @override
  State<_GiftCountdown> createState() => _GiftCountdownState();
}

class _GiftCountdownState extends State<_GiftCountdown> {
  late int _left = widget.seconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_left <= 0) return;
      setState(() => _left--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: widget.builder(giftClock(_left)));
}

/// How long Accept and Change stay off after a request first appears, so a
/// request swapped under his finger cannot be accepted by mistake.
const giftRequestArmDelay = Duration(milliseconds: 1500);

/// The caller's overlay card for a gift request from the callee. Accept and
/// Change wake up [giftRequestArmDelay] after the request id first shows (a
/// new id starts the delay again); Decline is always ready.
class IncomingGiftRequestCard extends StatefulWidget {
  const IncomingGiftRequestCard({
    required this.name,
    required this.request,
    required this.options,
    required this.busy,
    required this.onAccept,
    required this.onChange,
    required this.onDecline,
    this.compact = false,
    super.key,
  });

  final String name;
  final CallGiftRequest request;
  final CallGiftOptions? options;

  /// Accepting or declining is in flight.
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onChange;
  final VoidCallback onDecline;
  final bool compact;

  @override
  State<IncomingGiftRequestCard> createState() =>
      _IncomingGiftRequestCardState();
}

class _IncomingGiftRequestCardState extends State<IncomingGiftRequestCard> {
  Timer? _armTimer;
  bool _arming = true;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void didUpdateWidget(IncomingGiftRequestCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.request.id != widget.request.id) _arm();
  }

  void _arm() {
    _armTimer?.cancel();
    _arming = true;
    _armTimer = Timer(giftRequestArmDelay, () {
      if (mounted) setState(() => _arming = false);
    });
  }

  @override
  void dispose() {
    _armTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final request = widget.request;
    final options = widget.options;
    final busy = widget.busy;
    final compact = widget.compact;
    final onAccept = widget.onAccept;
    final onChange = widget.onChange;
    final onDecline = widget.onDecline;
    final name = widget.name;
    final canSend = options?.canSend ?? false;
    final max = options?.maxSendable ?? 0;
    final capReached = options != null && _giftCapReached(options);
    final capText = options == null ? null : _giftCapText(options);
    final declineOnly = !canSend || capReached;
    final tooMuch = canSend && request.coins > max;
    final String? hint = declineOnly
        ? (options == null
              ? l10n.callsGiftUnavailableNoCoins
              : giftLimitReason(options))
        : (tooMuch ? (capText ?? l10n.callsGiftRequestMaxHint(max)) : null);
    final canAccept = !declineOnly && !tooMuch && !busy && !_arming;
    final title = l10n.callsGiftRequestTitle(name, request.coins);
    // Fades in while the delay runs; spoken as "available in a moment".
    Widget arming(Widget button) => Semantics(
      hint: _arming ? l10n.callsGiftArmingHint : null,
      child: AnimatedOpacity(
        opacity: _arming ? 0.55 : 1,
        duration: const Duration(milliseconds: 300),
        child: button,
      ),
    );
    final accept = arming(
      GradientButton(
        label: l10n.callsGiftAccept,
        compact: compact,
        busy: busy,
        onPressed: canAccept ? onAccept : null,
      ),
    );
    final change = arming(
      AppOutlineButton(
        label: l10n.callsGiftChange,
        onPressed: busy || _arming ? null : onChange,
      ),
    );
    final decline = AppOutlineButton(
      label: l10n.callsGiftDecline,
      onPressed: busy ? null : onDecline,
    );
    // On short screens a long cap message shows two lines and ellipsizes;
    // screen readers still get all of it.
    final hintText = hint == null
        ? const SizedBox.shrink()
        : Semantics(
            label: hint,
            excludeSemantics: true,
            child: Text(
              hint,
              maxLines: compact ? 2 : null,
              overflow: compact ? TextOverflow.ellipsis : null,
              style: Styles.quicksandDynamic(
                size: compact ? 11 : 12,
                weight: FontWeight.w600,
                color: Palette.gold,
              ),
            ),
          );
    return _GiftOverlayShell(
      compact: compact,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const _GiftBadge(),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Announced once, when the card appears.
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        title,
                        style: Styles.quicksandDynamic(
                          size: compact ? 14 : 16,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _GiftCountdown(
                      key: ValueKey('countdown-${request.id}'),
                      seconds: request.expiresInSeconds ?? 60,
                      builder: (time) => Text(
                        l10n.callsGiftRequestExpires(time),
                        style: callSecondaryText(12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (hint != null) ...[SizedBox(height: compact ? 2 : 6), hintText],
          SizedBox(height: compact ? 4 : 12),
          if (declineOnly)
            decline
          else if (compact)
            Row(
              children: [
                Expanded(child: accept),
                const SizedBox(width: 6),
                Expanded(child: change),
                const SizedBox(width: 6),
                Expanded(child: decline),
              ],
            )
          else ...[
            accept,
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: change),
                const SizedBox(width: 8),
                Expanded(child: decline),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The callee's chip while her request waits for an answer.
class PendingGiftRequestChip extends StatelessWidget {
  const PendingGiftRequestChip({
    required this.name,
    required this.request,
    required this.cancelling,
    required this.onCancel,
    this.compact = false,
    super.key,
  });

  final String name;
  final CallGiftRequest request;
  final bool cancelling;
  final VoidCallback onCancel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return _GiftOverlayShell(
      compact: compact,
      child: Row(
        children: [
          const _GiftBadge(),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.callsGiftPendingTitle(name, request.coins),
                  style: Styles.quicksandDynamic(
                    size: compact ? 13 : 14,
                    weight: FontWeight.w700,
                  ),
                ),
                _GiftCountdown(
                  key: ValueKey('countdown-${request.id}'),
                  seconds: request.expiresInSeconds ?? 60,
                  builder: (time) => Text(time, style: callSecondaryText(12)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Semantics(
            button: true,
            enabled: !cancelling,
            excludeSemantics: true,
            label: l10n.callsGiftCancelSemantic,
            onTap: cancelling ? null : onCancel,
            child: TextButton(
              onPressed: cancelling ? null : onCancel,
              style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
              child: Text(l10n.callsGiftCancel),
            ),
          ),
        ],
      ),
    );
  }
}

class _GiftBadge extends StatelessWidget {
  const _GiftBadge();

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: Palette.gradient,
      boxShadow: Glass.buttonGlow,
    ),
    child: const Icon(Icons.card_giftcard, size: 19, color: Palette.white),
  );
}

class _GiftOverlayShell extends StatelessWidget {
  const _GiftOverlayShell({required this.compact, required this.child});

  final bool compact;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(12, 0, 12, compact ? 4 : 8),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Glass.sheetFill,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Glass.border),
          boxShadow: Glass.glow(alpha: .35),
        ),
        child: Padding(
          padding: EdgeInsets.all(compact ? 10 : 14),
          child: child,
        ),
      ),
    ),
  );
}
