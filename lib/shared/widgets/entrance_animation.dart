import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../style/motion.dart';

/// Remembers which items already played their entrance, so rebuilds, refresh
/// and scrolling an item out and back never replay it.
class EntranceTracker {
  final Set<Object> _shown = <Object>{};

  /// True the first time [id] is claimed, false afterwards.
  bool claim(Object id) => _shown.add(id);
}

/// Owns an [EntranceTracker] for one list or page. Put it above the scroll
/// view; every [EntranceAnimation] below shares it. It lives as long as the
/// page, so only items new to the page (next page, new filter results)
/// animate.
class EntranceScope extends StatefulWidget {
  const EntranceScope({required this.child, super.key});

  final Widget child;

  static EntranceTracker? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_EntranceScopeData>()?.tracker;

  @override
  State<EntranceScope> createState() => _EntranceScopeState();
}

class _EntranceScopeState extends State<EntranceScope> {
  final _tracker = EntranceTracker();

  @override
  Widget build(BuildContext context) =>
      _EntranceScopeData(tracker: _tracker, child: widget.child);
}

class _EntranceScopeData extends InheritedWidget {
  const _EntranceScopeData({required this.tracker, required super.child});

  final EntranceTracker tracker;

  @override
  bool updateShouldNotify(_EntranceScopeData oldWidget) =>
      tracker != oldWidget.tracker;
}

/// Fades [child] in while it rises [Motion.entranceOffset] pixels, once.
///
/// Only opacity and a paint transform change, never the layout size. The item
/// is keyed by [id] (use the item's stable id): the first time an id is built
/// under an [EntranceScope] it animates, later builds of the same id do not.
/// Without a scope each widget animates once when first built. Inside a
/// scrollable it waits, invisible, until it is on screen. With reduced
/// motion the child is shown as it is.
///
/// [index] is the item's position in its list; the first
/// [Motion.staggerMaxItems] items start a little later each.
class EntranceAnimation extends StatefulWidget {
  EntranceAnimation({required this.id, required this.child, this.index = 0})
    : super(key: ValueKey<Object>(id));

  final Object id;
  final int index;
  final Widget child;

  @override
  State<EntranceAnimation> createState() => _EntranceAnimationState();
}

class _EntranceAnimationState extends State<EntranceAnimation>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  CurvedAnimation? _opacity;
  Curve? _curve;
  ScrollPosition? _position;
  var _resolved = false;
  var _started = false;
  var _checkScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_resolved) return;
    _resolved = true;
    final tracker = EntranceScope.maybeOf(context);
    final first = tracker == null || tracker.claim(widget.id);
    if (!first || reduced) return;
    final delay = widget.index < Motion.staggerMaxItems
        ? Motion.staggerStep * widget.index
        : Duration.zero;
    final total = Motion.entranceDuration + delay;
    final begin = delay.inMicroseconds / total.inMicroseconds;
    final curve = Interval(begin, 1, curve: Motion.entranceCurve);
    final controller = AnimationController(vsync: this, duration: total);
    _curve = curve;
    _controller = controller;
    _opacity = CurvedAnimation(parent: controller, curve: curve);
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null) {
      _start();
      return;
    }
    // Hold at the first frame (invisible) until the item is on screen; the
    // list builds items a little before they scroll into view.
    _position = position..addListener(_onScroll);
    _scheduleCheck();
  }

  void _start() {
    if (_started) return;
    _started = true;
    _position?.removeListener(_onScroll);
    _position = null;
    _controller?.forward();
  }

  void _onScroll() => _scheduleCheck();

  /// Looks again after the frame is laid out, since scrolling and growing
  /// lists move items during layout.
  void _scheduleCheck() {
    if (_started || _checkScheduled) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      if (!mounted || _started) return;
      if (_inViewport()) _start();
    });
  }

  bool _inViewport() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final RenderObject? viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport is! RenderBox) return true;
    if (!viewport.hasSize) return false;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: viewport);
    return (topLeft & box.size).overlaps(Offset.zero & viewport.size);
  }

  @override
  void dispose() {
    _position?.removeListener(_onScroll);
    _opacity?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final opacity = _opacity;
    final curve = _curve;
    if (controller == null || opacity == null || curve == null) {
      return widget.child;
    }
    // A rebuild (list grew, viewport resized) may have brought it on screen.
    _scheduleCheck();
    return FadeTransition(
      opacity: opacity,
      child: AnimatedBuilder(
        animation: controller,
        child: widget.child,
        builder: (context, child) => Transform.translate(
          offset: Offset(
            0,
            (1 - curve.transform(controller.value)) * Motion.entranceOffset,
          ),
          child: child,
        ),
      ),
    );
  }
}
