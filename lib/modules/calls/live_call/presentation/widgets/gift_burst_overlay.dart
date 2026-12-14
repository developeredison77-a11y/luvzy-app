import 'package:flutter/material.dart';

import '../../../domain/entities/call_gift.dart';
import 'gift_image.dart';

/// A short pop of the gift's picture over the call when a gift is sent or
/// received. Runs once each time [seq] changes to a value above 0 (the gift
/// panel's notice counter). With reduced motion it only fades, with no
/// scaling. Never takes touches and is hidden from screen readers (a toast
/// already says it).
class GiftBurstOverlay extends StatefulWidget {
  const GiftBurstOverlay({
    required this.seq,
    required this.gift,
    this.size = 120,
    super.key,
  });

  /// Counts up with every new gift; the burst plays when it changes.
  final int seq;

  /// The gift to show; null shows the plain gift icon.
  final CallGiftInfo? gift;
  final double size;

  /// How long one burst lasts.
  static const duration = Duration(milliseconds: 1500);

  @override
  State<GiftBurstOverlay> createState() => _GiftBurstOverlayState();
}

class _GiftBurstOverlayState extends State<GiftBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: GiftBurstOverlay.duration,
  );

  // The gift of the burst on screen; kept so a later notice cannot swap it
  // mid-animation.
  CallGiftInfo? _shown;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(GiftBurstOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.seq != oldWidget.seq && widget.seq > 0) {
      _shown = widget.gift;
      _controller.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final t = _controller.value;
            if (!_controller.isAnimating) return const SizedBox.shrink();
            // Pop in over the first 30%, hold, fade out over the last 40%.
            final grow = Curves.easeOutBack.transform((t / .3).clamp(0.0, 1.0));
            final fade = t < .6 ? 1.0 : (1 - (t - .6) / .4).clamp(0.0, 1.0);
            return Opacity(
              opacity: fade,
              child: Transform.scale(
                scale: reduced ? 1 : .4 + .6 * grow,
                child: child,
              ),
            );
          },
          child: GiftImage(imageUrl: _shown?.imageUrl, size: widget.size),
        ),
      ),
    );
  }
}
