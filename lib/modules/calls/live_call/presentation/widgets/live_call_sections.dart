import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import 'call_visuals.dart';

const _textShadow = [Shadow(blurRadius: 8, color: Color(0x73000000))];

/// Muted white text over the call backdrop.
TextStyle callSecondaryText(double size) => Styles.quicksandDynamic(
  size: size,
  color: Palette.white.withValues(alpha: 0.7),
);

/// Peer avatar, name, status chip and the running time.
class CallTopBar extends StatelessWidget {
  const CallTopBar({
    required this.compact,
    required this.name,
    required this.photoUrl,
    required this.video,
    required this.subtitle,
    required this.chip,
    required this.chipColor,
    this.onMinimize,
    this.onSafety,
    super.key,
  });

  final bool compact;
  final String name;
  final String? photoUrl;
  final bool video;
  final String subtitle;
  final String chip;
  final Color chipColor;

  /// Shown as a minimize button: leaves the screen, the call keeps running in
  /// the floating call window.
  final VoidCallback? onMinimize;

  /// Shown as a shield button: report or block the other person.
  final VoidCallback? onSafety;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, compact ? 4 : 8, 16, compact ? 2 : 6),
      child: Row(
        children: [
          MemberAvatar(
            name: name,
            photoUrl: photoUrl,
            size: compact ? 36 : 42,
            border: true,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  video
                      ? l10n.callsLiveTitleVideo(name)
                      : l10n.callsLiveTitleAudio(name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Styles.quicksandDynamic(
                    size: 16,
                    weight: FontWeight.w800,
                  ).copyWith(shadows: _textShadow),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: callSecondaryText(12).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _StatusChip(label: chip, color: chipColor),
          if (onSafety != null) ...[
            const SizedBox(width: 4),
            IconButton(
              key: const ValueKey('call-safety'),
              onPressed: onSafety,
              tooltip: l10n.safetyMenuTooltip,
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.shield_outlined,
                color: Palette.white,
                size: 22,
              ),
            ),
          ],
          if (onMinimize != null) ...[
            const SizedBox(width: 4),
            IconButton(
              key: const ValueKey('call-minimize'),
              onPressed: onMinimize,
              tooltip: l10n.callsPipMinimizeSemantic,
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.picture_in_picture_alt_rounded,
                color: Palette.white,
                size: 22,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Glass.pillFill,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.7)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Styles.quicksandDynamic(
            size: 11,
            weight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
      ],
    ),
  );
}

/// Coin balance (caller), earnings (host) or "Free call", with the add-coins
/// action for a paying caller.
class CoinPill extends StatelessWidget {
  const CoinPill({
    required this.text,
    required this.low,
    required this.compact,
    this.onAddCoins,
    super.key,
  });

  final bool compact;
  final String text;
  final bool low;
  final VoidCallback? onAddCoins;

  @override
  Widget build(BuildContext context) {
    final border = low ? Palette.gold : Glass.border;
    final onAddCoins = this.onAddCoins;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          key: const ValueKey('coin-pill'),
          constraints: BoxConstraints(minHeight: compact ? 36 : 40),
          padding: EdgeInsetsDirectional.only(
            start: 12,
            end: onAddCoins == null ? 14 : 2,
          ),
          decoration: BoxDecoration(
            color: Glass.pillFill,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border),
            boxShadow: low ? null : Glass.glow(alpha: .25, blur: 14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.monetization_on_outlined,
                color: Palette.gold,
                size: 20,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Styles.quicksandDynamic(
                    size: 12,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              if (onAddCoins != null)
                IconButton(
                  onPressed: onAddCoins,
                  icon: const Icon(Icons.add_circle_outline),
                  tooltip: appText.callsLiveAddCoins,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small "muted" badge for the other person's microphone.
class PeerMutedPill extends StatelessWidget {
  const PeerMutedPill({required this.name, super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final text = appText.callsLivePeerMuted(name);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Semantics(
          liveRegion: true,
          container: true,
          label: text,
          excludeSemantics: true,
          child: Container(
            key: const ValueKey('peer-muted-pill'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Glass.pillFill,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Glass.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.mic_off, color: Palette.white, size: 16),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Styles.quicksandDynamic(
                      size: 12,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Large avatar with ripple, headline and subline; on audio calls also the
/// live clock and a sound wave.
class CallCenter extends StatelessWidget {
  const CallCenter({
    required this.name,
    required this.photoUrl,
    required this.headline,
    required this.subline,
    required this.pulse,
    required this.audioClock,
    required this.compact,
    super.key,
  });

  final String name;
  final String? photoUrl;
  final String headline;
  final String subline;
  final bool pulse;
  final String? audioClock;
  final bool compact;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final avatar = math.max(
        64.0,
        math.min(
          compact ? 110.0 : 190.0,
          math.min(box.maxWidth * 0.42, box.maxHeight * 0.34),
        ),
      );
      final clock = audioClock;
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: math.max(200.0, box.maxWidth - 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PulseAvatar(
                  name: name,
                  photoUrl: photoUrl,
                  size: avatar,
                  animate: pulse,
                  avatarKey: const ValueKey('call-center-avatar'),
                ),
                const SizedBox(height: 8),
                // Only the status text is a live region. The per-second clock
                // below must not be, or screen readers would read it out
                // every second.
                Semantics(
                  liveRegion: true,
                  container: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        headline,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.quicksandDynamic(
                          size: 26,
                          weight: FontWeight.w800,
                        ).copyWith(shadows: _textShadow),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subline,
                        textAlign: TextAlign.center,
                        style: callSecondaryText(14),
                      ),
                    ],
                  ),
                ),
                if (clock != null) ...[
                  const SizedBox(height: 14),
                  Semantics(
                    key: const ValueKey('audio-clock-semantics'),
                    container: true,
                    label: appText.callsLiveDuration,
                    value: clock,
                    excludeSemantics: true,
                    child: Text(
                      clock,
                      style:
                          Styles.quicksandDynamic(
                            size: 40,
                            weight: FontWeight.w300,
                            letterSpacing: 2,
                          ).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const SoundWave(),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// "Low balance" or "Call ending soon" with a countdown, floating above the
/// controls. The whole banner opens the wallet when [onBuyCoins] is set. The
/// countdown changes every second, so it is not a live region.
class LowBalanceBanner extends StatelessWidget {
  const LowBalanceBanner({
    required this.compact,
    required this.maxWidth,
    required this.secondsRemaining,
    this.talkSecondsRemaining,
    this.warn = false,
    this.onBuyCoins,
    super.key,
  });

  final bool compact;
  final double maxWidth;
  final int? secondsRemaining;

  /// Whole talk time left, when the server reports it.
  final int? talkSecondsRemaining;

  /// A time-warning stage (2 min, 1 min, 30 s) is active.
  final bool warn;
  final VoidCallback? onBuyCoins;

  static String _clock(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final seconds = secondsRemaining;
    final talk = talkSecondsRemaining;
    final timed = warn && talk != null;
    final title = timed
        ? l10n.callsTimeWarningTitle
        : l10n.callsScreenLowBalance;
    final message = timed
        ? l10n.callsTimeWarningCountdown(_clock(talk))
        : seconds != null
        ? l10n.callsLiveLowSeconds(seconds)
        : l10n.callsLiveLowUnknown;
    final buy = onBuyCoins;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.15;
    Widget card(bool chevron) => AppCard(
      onTap: buy,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Palette.gold),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(title, style: Styles.quicksand14Bold)),
                    if (buy != null) ...[
                      const SizedBox(width: 8),
                      // Big text: a chevron keeps the title on one line.
                      if (chevron)
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Palette.gold,
                          size: 20,
                        )
                      else
                        Text(
                          l10n.callsTimeWarningBuyCoins,
                          style: Styles.quicksand12.copyWith(
                            color: Palette.gold,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: Styles.quicksand12.copyWith(
                    color: AppColors.of(context).textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, compact ? 4 : 10),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          // Leave the preview's side corner slots free.
          constraints: BoxConstraints(maxWidth: maxWidth),
          // A narrow banner (split screen) swaps the label for a chevron.
          child: LayoutBuilder(
            builder: (context, box) {
              final cardWidget = card(largeText || box.maxWidth < 280);
              return buy == null
                  ? cardWidget
                  : Semantics(
                      button: true,
                      container: true,
                      label:
                          '$title. $message ${l10n.callsTimeWarningBuyCoins}',
                      excludeSemantics: true,
                      onTap: buy,
                      child: cardWidget,
                    );
            },
          ),
        ),
      ),
    );
  }
}

/// Mute, speaker, camera, flip and the prominent End call button.
class CallControls extends StatelessWidget {
  const CallControls({
    required this.video,
    required this.muted,
    required this.speakerOn,
    required this.cameraOff,
    required this.compact,
    required this.tight,
    required this.onMute,
    required this.onSpeaker,
    required this.onCamera,
    required this.onFlip,
    required this.onEnd,
    this.giftLabel,
    this.giftSemantic,
    this.giftHint,
    this.giftMuted = false,
    this.onGift,
    super.key,
  });

  final bool video;
  final bool muted;
  final bool speakerOn;
  final bool cameraOff;
  final bool compact;
  final bool tight;
  final VoidCallback onMute;
  final VoidCallback onSpeaker;
  final VoidCallback onCamera;

  /// Null (dimmed, inert) while there is no camera to flip.
  final VoidCallback? onFlip;
  final VoidCallback onEnd;

  /// The gift button's caption ("Gift" or "Ask gift"); null hides it.
  final String? giftLabel;

  /// Spoken label, including why the button is off when [onGift] is null.
  final String? giftSemantic;

  /// Spoken reason the gift button will only explain itself.
  final String? giftHint;

  /// Dims the gift button although it is tappable (a tap shows the reason).
  final bool giftMuted;

  /// Null shows the gift button dimmed and inert.
  final VoidCallback? onGift;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final l10n = appText;
      final dense = compact || tight;
      final small = compact ? 44.0 : (dense ? 48.0 : 56.0);
      final giftLabel = this.giftLabel;
      final count = (video ? 4 : 2) + (giftLabel == null ? 0 : 1);
      final inner = box.maxWidth - 32;
      // Every secondary button gets an equal slot so the row never wraps on
      // a narrow phone; captions shrink to fit their slot.
      final slot = math
          .max(
            56.0,
            math.min(
              88.0,
              (inner - 12 * (count - 1) - (compact ? 90 : 0)) / (count),
            ),
          )
          .toDouble();
      final secondary = <Widget>[
        CallRoundButton(
          icon: muted ? Icons.mic_off : Icons.mic_none,
          label: muted ? l10n.callsLiveMicMuted : l10n.callsLiveMic,
          semanticLabel: muted
              ? l10n.callsLiveUnmuteSemantic
              : l10n.callsLiveMuteSemantic,
          active: muted,
          size: small,
          width: slot,
          onTap: onMute,
        ),
        CallRoundButton(
          icon: speakerOn
              ? Icons.volume_up_outlined
              : Icons.volume_down_outlined,
          label: speakerOn
              ? l10n.callsScreenSpeaker
              : l10n.callsScreenSpeakerOff,
          semanticLabel: speakerOn
              ? l10n.callsScreenSpeakerOn
              : l10n.callsScreenSpeakerOff,
          active: speakerOn,
          size: small,
          width: slot,
          onTap: onSpeaker,
        ),
        if (video) ...[
          CallRoundButton(
            icon: cameraOff
                ? Icons.videocam_off_outlined
                : Icons.videocam_outlined,
            label: cameraOff
                ? l10n.callsScreenCameraOff
                : l10n.callsScreenCamera,
            semanticLabel: cameraOff
                ? l10n.callsLiveCameraOnSemantic
                : l10n.callsLiveCameraOffSemantic,
            active: cameraOff,
            size: small,
            width: slot,
            onTap: onCamera,
          ),
          CallRoundButton(
            icon: Icons.cameraswitch_outlined,
            label: l10n.callsLiveFlip,
            semanticLabel: l10n.callsLiveFlipSemantic,
            size: small,
            width: slot,
            onTap: onFlip,
          ),
        ],
        if (giftLabel != null)
          Tooltip(
            // Says why the button is off (long-press / hover).
            message: giftMuted
                ? (giftHint ?? '')
                : (onGift == null ? (giftSemantic ?? '') : ''),
            excludeFromSemantics: true,
            child: CallRoundButton(
              icon: Icons.card_giftcard,
              label: giftLabel,
              semanticLabel: giftSemantic,
              semanticHint: giftHint,
              muted: giftMuted,
              size: small,
              width: slot,
              onTap: onGift,
            ),
          ),
      ];
      final end = Tooltip(
        message: l10n.callsScreenEndCall,
        excludeFromSemantics: true,
        child: CallRoundButton(
          icon: Icons.call_end,
          label: l10n.callsScreenEndCall,
          background: callEndRed,
          size: compact
              ? 54
              : tight
              ? 64
              : 72,
          onTap: onEnd,
        ),
      );
      return Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          compact ? 2 : (dense ? 6 : 12),
          16,
          compact ? 6 : (dense ? 10 : 20),
        ),
        child: compact
            ? Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [...secondary, end],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: secondary,
                  ),
                  SizedBox(height: dense ? 10 : 14),
                  end,
                ],
              ),
      );
    },
  );
}

/// Stand-in for the local camera while it is off or not ready.
class PreviewPlaceholder extends StatelessWidget {
  const PreviewPlaceholder({required this.cameraOff, super.key});

  final bool cameraOff;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Palette.surface3, Palette.surface],
      ),
    ),
    child: Center(
      child: Icon(
        cameraOff ? Icons.videocam_off_outlined : Icons.person_outline,
        size: 34,
        color: Palette.muted,
      ),
    ),
  );
}

enum _Corner { topLeft, topRight, bottomLeft, bottomRight }

/// Floating local preview. Dragged freely (kept on screen) and, on release,
/// glides to the nearest corner.
class DraggablePreview extends StatefulWidget {
  const DraggablePreview({
    required this.area,
    required this.insets,
    required this.size,
    required this.topReserve,
    required this.bottomReserve,
    required this.child,
    this.onTap,
    this.tapSemantic,
    super.key,
  });

  final Size area;
  final EdgeInsets insets;
  final Size size;

  /// A tap (never a drag) on the preview; null when there is nothing to do.
  final VoidCallback? onTap;

  /// What the tap does, for screen readers.
  final String? tapSemantic;

  /// Space kept free at the top and bottom of the corner slots (top bar and
  /// controls); a drag may still cross it.
  final double topReserve;
  final double bottomReserve;
  final Widget child;

  @override
  State<DraggablePreview> createState() => _DraggablePreviewState();
}

class _DraggablePreviewState extends State<DraggablePreview> {
  static const _margin = 12.0;
  _Corner _corner = _Corner.topRight;

  /// Top-left while the finger is down; null when resting in a corner.
  Offset? _drag;

  /// Glide only to a corner chosen by a release; layout changes (a measured
  /// section, rotation) move the preview at once.
  bool _glide = false;

  @override
  void didUpdateWidget(DraggablePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.area != widget.area ||
        oldWidget.insets != widget.insets ||
        oldWidget.size != widget.size ||
        oldWidget.topReserve != widget.topReserve ||
        oldWidget.bottomReserve != widget.bottomReserve) {
      _glide = false;
    }
  }

  Rect get _bounds {
    final a = widget.area;
    final i = widget.insets;
    final s = widget.size;
    final left = i.left + _margin;
    final top = i.top + _margin;
    return Rect.fromLTRB(
      left,
      top,
      math.max(left, a.width - i.right - _margin - s.width),
      math.max(top, a.height - i.bottom - _margin - s.height),
    );
  }

  Offset _clamp(Offset o) {
    final b = _bounds;
    return Offset(o.dx.clamp(b.left, b.right), o.dy.clamp(b.top, b.bottom));
  }

  Offset _cornerOffset(_Corner corner) {
    final b = _bounds;
    final a = widget.area;
    final i = widget.insets;
    final s = widget.size;
    final topY = i.top + widget.topReserve;
    final bottomY = a.height - i.bottom - widget.bottomReserve - s.height;
    final left = corner == _Corner.topLeft || corner == _Corner.bottomLeft;
    final top = corner == _Corner.topLeft || corner == _Corner.topRight;
    return _clamp(
      Offset(left ? b.left : b.right, top ? topY : math.max(topY, bottomY)),
    );
  }

  void _snap() {
    final current = _drag;
    if (current == null) return;
    final center =
        current + Offset(widget.size.width / 2, widget.size.height / 2);
    final left = center.dx < widget.area.width / 2;
    final top = center.dy < widget.area.height / 2;
    setState(() {
      _drag = null;
      _glide = true;
      _corner = top
          ? (left ? _Corner.topLeft : _Corner.topRight)
          : (left ? _Corner.bottomLeft : _Corner.bottomRight);
    });
  }

  @override
  Widget build(BuildContext context) {
    final drag = _drag;
    final position = drag != null ? _clamp(drag) : _cornerOffset(_corner);
    final animate =
        _glide && drag == null && !MediaQuery.disableAnimationsOf(context);
    return AnimatedPositioned(
      duration: animate ? const Duration(milliseconds: 240) : Duration.zero,
      curve: Curves.easeOutCubic,
      left: position.dx,
      top: position.dy,
      width: widget.size.width,
      height: widget.size.height,
      child: Semantics(
        label: appText.callsLivePreviewSemantic,
        hint: widget.tapSemantic,
        button: widget.onTap != null,
        onTap: widget.onTap,
        child: GestureDetector(
          key: const ValueKey('local-preview'),
          onTap: widget.onTap,
          onPanStart: (_) =>
              setState(() => _drag = _drag ?? _cornerOffset(_corner)),
          onPanUpdate: (details) => setState(
            () => _drag = _clamp(
              (_drag ?? _cornerOffset(_corner)) + details.delta,
            ),
          ),
          onPanEnd: (_) => _snap(),
          onPanCancel: _snap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Glass.border, width: 1.5),
              boxShadow: Glass.glow(alpha: .45, blur: 18),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16.5),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
