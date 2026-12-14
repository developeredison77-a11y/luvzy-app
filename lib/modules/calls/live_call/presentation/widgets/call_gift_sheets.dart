import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/call_gift.dart';
import '../../../domain/entities/gift_catalog_item.dart';
import '../bloc/active_call_bloc.dart';
import '../bloc/active_call_event.dart';
import '../bloc/active_call_state.dart';
import 'call_visuals.dart';
import 'gift_image.dart';
import 'live_call_sections.dart' show callSecondaryText;

/// `m:ss` for a countdown.
String giftClock(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  return '${safe ~/ 60}:${(safe % 60).toString().padLeft(2, '0')}';
}

/// Opens the sheet where the caller picks a gift to send.
Future<void> showGiftSendSheet(
  BuildContext context, {
  required String peerName,
}) => _showGiftSheet(context, GiftSendSheet(peerName: peerName));

/// Opens the sheet where the callee picks a gift to ask for.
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

/// The caller picks a gift from the catalog and sends it. See
/// [showGiftSendSheet].
class GiftSendSheet extends StatelessWidget {
  const GiftSendSheet({required this.peerName, super.key});

  final String peerName;

  @override
  Widget build(BuildContext context) =>
      _GiftSheet(mode: _GiftMode.send, peerName: peerName);
}

/// The callee picks a gift from the catalog and asks for it.
class GiftRequestSheet extends StatelessWidget {
  const GiftRequestSheet({required this.peerName, super.key});

  final String peerName;

  @override
  Widget build(BuildContext context) =>
      _GiftSheet(mode: _GiftMode.ask, peerName: peerName);
}

enum _GiftMode { send, ask }

class _GiftSheet extends StatefulWidget {
  const _GiftSheet({required this.mode, required this.peerName});

  final _GiftMode mode;
  final String peerName;

  @override
  State<_GiftSheet> createState() => _GiftSheetState();
}

class _GiftSheetState extends State<_GiftSheet> {
  // The gift tapped, by id; its price and name come from the live catalog.
  int? _selectedId;

  // The failure number this sheet has already shown or outdated by a new
  // pick; a newer one is the server's answer to the gift just submitted.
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
    final bloc = context.read<ActiveCallBloc>();
    final state = bloc.state;
    if (state is ActiveCallLive) {
      _seenFailureSeq = state.gift.failureSeq;
      // Normally loaded already; ask again if it never was.
      if (state.gift.catalogStatus == CallGiftCatalogStatus.idle) {
        bloc.add(const ActiveCallGiftCatalogRequested());
      }
    }
  }

  void _dismissServerError() {
    final state = context.read<ActiveCallBloc>().state;
    if (state is ActiveCallLive) _seenFailureSeq = state.gift.failureSeq;
  }

  void _pick(int id) => setState(() {
    _dismissServerError();
    _selectedId = id;
  });

  void _submit(GiftCatalogItem gift) {
    final bloc = context.read<ActiveCallBloc>();
    switch (widget.mode) {
      case _GiftMode.send:
        bloc.add(CallGiftSendRequested(gift));
      case _GiftMode.ask:
        bloc.add(CallGiftRequestSubmitted(gift));
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<ActiveCallBloc, ActiveCallState>(
        // Closes after a successful action (busy ends without a new failure)
        // and when the sheet no longer applies (call over).
        listenWhen: (previous, next) {
          if (next is! ActiveCallLive || next.gift.options == null) return true;
          if (previous is! ActiveCallLive) return false;
          // The gift went through, seen as the answer or, after a lost
          // answer, as a refresh: either way there is nothing left to send.
          if (widget.mode == _GiftMode.send &&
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
    final ask = widget.mode == _GiftMode.ask;
    final busy = live.gift.isBusy;
    final now = context.read<ActiveCallBloc>().clock;
    final cooldown = ask ? _cooldownLeft(live.gift, options, now) : null;
    final open = ask ? options.canRequest : options.canSend;
    final name = callPeerName(context, widget.peerName);
    final maxSendable = options.maxSendable;

    // A tile is on only when gifts are on and (to send) the price fits.
    bool enabled(GiftCatalogItem gift) =>
        open && !busy && (ask || gift.coinPrice <= maxSendable);

    GiftCatalogItem? selected;
    for (final gift in live.gift.catalog) {
      if (gift.id == _selectedId && enabled(gift)) selected = gift;
    }
    final serverMessage = live.gift.failureSeq != _seenFailureSeq && !busy
        ? (live.gift.failureMessage?.trim().isNotEmpty ?? false
              ? live.gift.failureMessage!
              : l10n.callsGiftFailed)
        : null;
    final muted = Styles.quicksand12.copyWith(color: colors.textMuted);
    final rate = live.call?.rateCoinsPerMinute ?? 0;
    final minutes = !ask && selected != null
        ? _minutesAfter(live, selected.coinPrice, rate)
        : null;
    final balance = live.balance;
    final String? limitNote;
    if (ask || !open) {
      limitNote = null;
    } else {
      limitNote =
          _giftCapText(options) ??
          (live.gift.catalog.any((gift) => gift.coinPrice > maxSendable)
              ? l10n.callsGiftMaxNote(maxSendable)
              : null);
    }
    return SafeArea(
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
                ask ? l10n.callsGiftAskTitle : l10n.callsGiftSendTitle,
                style: Styles.quicksandDynamic(
                  size: 22,
                  weight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              ask
                  ? l10n.callsGiftAskSubtitle(name)
                  : l10n.callsGiftSendSubtitle(name),
              style: muted,
            ),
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
            if (!open && ask && cooldown != null)
              _CooldownNote(until: options.cooldownUntil!, now: now)
            else if (!open)
              _UnavailableNote(
                text: ask
                    ? _askUnavailable(live.gift, options)
                    : giftLimitReason(options),
              ),
            if (!open) const SizedBox(height: 12),
            _catalogView(live.gift, enabled, selected),
            if (limitNote != null) ...[
              const SizedBox(height: 10),
              Text(
                limitNote,
                style: Styles.quicksandDynamic(
                  size: 12,
                  weight: FontWeight.w600,
                  color: Palette.gold,
                ),
              ),
            ],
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
            if (serverMessage != null) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(
                  serverMessage,
                  style: Styles.quicksandDynamic(
                    size: 13,
                    weight: FontWeight.w700,
                    color: Palette.danger,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            GradientButton(
              label: selected == null
                  ? (ask
                        ? l10n.callsGiftAskActionEmpty
                        : l10n.callsGiftSendActionEmpty)
                  : (ask
                        ? l10n.callsGiftAskAction(selected.name)
                        : l10n.callsGiftSendAction(
                            selected.name,
                            selected.coinPrice,
                          )),
              icon: Icons.card_giftcard,
              busy: busy,
              onPressed: selected == null || busy
                  ? null
                  : () => _submit(selected!),
            ),
          ],
        ),
      ),
    );
  }

  /// The grid, or what stands in for it while the catalog is not there.
  Widget _catalogView(
    CallGiftPanel gift,
    bool Function(GiftCatalogItem) enabled,
    GiftCatalogItem? selected,
  ) {
    final l10n = appText;
    switch (gift.catalogStatus) {
      case CallGiftCatalogStatus.idle:
      case CallGiftCatalogStatus.loading:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Semantics(
              label: l10n.callsGiftCatalogLoading,
              child: const SizedBox(
                key: ValueKey('gift-catalog-loading'),
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
            ),
          ),
        );
      case CallGiftCatalogStatus.failed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _UnavailableNote(text: l10n.callsGiftCatalogFailed),
            const SizedBox(height: 10),
            AppOutlineButton(
              label: l10n.callsGiftCatalogRetry,
              onPressed: () => context.read<ActiveCallBloc>().add(
                const ActiveCallGiftCatalogRequested(),
              ),
            ),
          ],
        );
      case CallGiftCatalogStatus.loaded:
        if (gift.catalog.isEmpty) {
          return _UnavailableNote(text: l10n.callsGiftCatalogEmpty);
        }
        return LayoutBuilder(
          builder: (context, box) {
            const gap = 8.0;
            // Four across on phones; fewer when the sheet is very narrow.
            final columns = box.maxWidth >= 300
                ? 4
                : (box.maxWidth >= 220 ? 3 : 2);
            final width = (box.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final item in gift.catalog)
                  SizedBox(
                    width: width,
                    child: _GiftTile(
                      key: ValueKey('gift-tile-${item.id}'),
                      gift: item,
                      selected: selected?.id == item.id,
                      enabled: enabled(item),
                      onTap: () => _pick(item.id),
                    ),
                  ),
              ],
            );
          },
        );
    }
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

/// One gift of the grid: picture, name and price.
class _GiftTile extends StatelessWidget {
  const _GiftTile({
    required this.gift,
    required this.selected,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final GiftCatalogItem gift;
  final bool selected;
  final bool enabled;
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
      label: enabled
          ? l10n.callsGiftTileSemantic(gift.name, gift.coinPrice)
          : l10n.callsGiftTileSemanticOff(gift.name, gift.coinPrice),
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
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
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                child: LayoutBuilder(
                  builder: (context, box) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GiftImage(
                        imageUrl: gift.imageUrl,
                        size: (box.maxWidth * .75).clamp(32.0, 64.0),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        gift.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Styles.quicksandDynamic(
                          size: 12,
                          weight: FontWeight.w700,
                          color: selected ? Palette.white : colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.monetization_on_rounded,
                            size: 12,
                            color: Palette.gold,
                          ),
                          const SizedBox(width: 2),
                          Flexible(
                            child: Text(
                              '${gift.coinPrice}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Styles.quicksandDynamic(
                                size: 12,
                                weight: FontWeight.w800,
                                color: selected
                                    ? Palette.white
                                    : colors.textPrimary,
                              ),
                            ),
                          ),
                        ],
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

/// Coins left under the cap that sets the send limit, or null when no cap
/// does (or an older server sent none).
int? _giftCapRemaining(CallGiftOptions options) => switch (options.limit) {
  CallGiftLimit.dailyCap => options.dailyRemaining ?? options.maxSendable,
  CallGiftLimit.pairCap => options.pairRemaining ?? options.maxSendable,
  _ => null,
};

/// A cap leaves nothing to send.
bool _giftCapReached(CallGiftOptions options) {
  final left = _giftCapRemaining(options);
  return left != null && left <= 0;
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
  final reached = left <= 0;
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

/// How long Send stays off after a request first appears, so a request
/// swapped under his finger cannot be accepted by mistake.
const giftRequestArmDelay = Duration(milliseconds: 1500);

/// The caller's overlay card for a gift request from the callee: the gift's
/// picture, name and coins, with Send and Decline. Send wakes up
/// [giftRequestArmDelay] after the request id first shows (a new id starts
/// the delay again); Decline is always ready. There is no way to change the
/// gift or its price: he sends what was asked or declines.
class IncomingGiftRequestCard extends StatefulWidget {
  const IncomingGiftRequestCard({
    required this.name,
    required this.request,
    required this.options,
    required this.busy,
    required this.onSend,
    required this.onDecline,
    this.compact = false,
    super.key,
  });

  final String name;
  final CallGiftRequest request;
  final CallGiftOptions? options;

  /// Sending or declining is in flight.
  final bool busy;
  final VoidCallback onSend;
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
    final name = widget.name;
    final max = options?.maxSendable ?? 0;
    final capReached = options != null && _giftCapReached(options);
    final capText = options == null ? null : _giftCapText(options);
    // Judged against this request's own coins, not `canSend`: the request
    // keeps the price it was asked at, even if the cheapest gift in the list
    // now costs more (or the list is empty).
    final declineOnly = options == null || max <= 0 || capReached;
    final tooMuch = !declineOnly && request.coins > max;
    final String? hint = declineOnly
        ? (options == null
              ? l10n.callsGiftUnavailableNoCoins
              : giftLimitReason(options))
        : (tooMuch ? (capText ?? l10n.callsGiftRequestMaxHint(max)) : null);
    final canAccept = !declineOnly && !tooMuch && !busy && !_arming;
    final title = l10n.callsGiftRequestTitle(name, request.gift.name);
    // Fades in while the delay runs; spoken as "available in a moment".
    final send = Semantics(
      hint: _arming ? l10n.callsGiftArmingHint : null,
      child: AnimatedOpacity(
        opacity: _arming ? 0.55 : 1,
        duration: const Duration(milliseconds: 300),
        child: GradientButton(
          label: l10n.callsGiftCardSend,
          compact: compact,
          busy: busy,
          onPressed: canAccept ? widget.onSend : null,
        ),
      ),
    );
    final decline = AppOutlineButton(
      label: l10n.callsGiftDecline,
      onPressed: busy ? null : widget.onDecline,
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
              GiftImage(
                imageUrl: request.gift.imageUrl,
                size: compact ? 40 : 52,
              ),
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
                      builder: (time) => Row(
                        children: [
                          Text(
                            l10n.callsGiftCoins(request.coins),
                            style: Styles.quicksandDynamic(
                              size: 13,
                              weight: FontWeight.w800,
                              color: Palette.gold,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              l10n.callsGiftRequestExpires(time),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: callSecondaryText(12),
                            ),
                          ),
                        ],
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
          else
            Row(
              children: [
                Expanded(child: send),
                SizedBox(width: compact ? 6 : 8),
                Expanded(child: decline),
              ],
            ),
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
          GiftImage(imageUrl: request.gift.imageUrl, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.callsGiftPendingTitle(name, request.gift.name),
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
