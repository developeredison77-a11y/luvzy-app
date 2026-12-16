import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../style/motion.dart';

/// Remembers which items already played their entrance, so rebuilds, refresh
/// and scrolling an item out and back never replay it. Also staggers the
/// items that start in the same frame.
class EntranceTracker {
  final Set<Object> _shown = <Object>{};
  final Map<ScrollPosition, ScrollSpeed> _speeds = {};

  /// The speed sampler of [position], started the first time it is asked for
  /// (when the list's first item is built, well before any fling).
  ScrollSpeed speedOf(ScrollPosition position) =>
      _speeds.putIfAbsent(position, () => ScrollSpeed(position));

  /// Stops every sampler.
  void dispose() {
    for (final speed in _speeds.values) {
      speed.dispose();
    }
    _speeds.clear();
  }

  var _batch = 0;
  var _batchResetScheduled = false;

  /// True once [id] has appeared (started or skipped its entrance).
  bool hasShown(Object id) => _shown.contains(id);

  /// Records that [id] has appeared.
  void markShown(Object id) => _shown.add(id);

  /// The stagger delay for the next item starting in this frame: the first
  /// starts at once, each further one a step later, up to the cap.
  Duration nextDelay() {
    final slot = _batch++;
    if (!_batchResetScheduled) {
      _batchResetScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _batch = 0;
        _batchResetScheduled = false;
      });
    }
    return Motion.staggerStep *
        (slot < Motion.staggerMaxItems ? slot : Motion.staggerMaxItems - 1);
  }
}

/// Samples how fast [position] moves on animation frames (a fling or an
/// animated scroll). Drags are not sampled, so a drag reads as 0.
class ScrollSpeed {
  ScrollSpeed(this.position) {
    position.addListener(_sample);
  }

  final ScrollPosition position;
  double? _lastPixels;
  Duration? _lastFrame;
  var _velocity = 0.0;

  void _sample() {
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase != SchedulerPhase.transientCallbacks) return;
    final now = binding.currentFrameTimeStamp;
    final pixels = position.pixels;
    final lastPixels = _lastPixels;
    final lastFrame = _lastFrame;
    if (lastPixels != null && lastFrame != null && now > lastFrame) {
      final seconds = (now - lastFrame).inMicroseconds / 1e6;
      _velocity = seconds < 0.1 ? (pixels - lastPixels) / seconds : 0;
    }
    _lastPixels = pixels;
    _lastFrame = now;
  }

  /// Pixels per second of the latest frames, or 0 when the list has not moved
  /// on a frame in the last 100 ms. Read it during or after a frame.
  double get current {
    final lastFrame = _lastFrame;
    if (lastFrame == null) return 0;
    final age = SchedulerBinding.instance.currentFrameTimeStamp - lastFrame;
    return age > const Duration(milliseconds: 100) ? 0 : _velocity.abs();
  }

  void dispose() => position.removeListener(_sample);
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
  void dispose() {
    _tracker.dispose();
    super.dispose();
  }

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
/// is keyed by [id] (use the item's stable id): the first time an id appears
/// under an [EntranceScope] it animates, later builds of the same id do not.
/// Without a scope each widget animates once when first built.
///
/// Inside a scrollable it waits, invisible, until it is on screen: a list
/// builds items a little before they scroll into view, and an item built
/// there but dropped again before it was seen still animates when it really
/// appears. Items that come into view together are staggered
/// ([Motion.staggerStep]); during a fast fling
/// ([Motion.entranceSkipVelocity]) they appear at once. With reduced motion
/// the child is shown as it is.
///
/// [index] is the item's position in its list; it staggers items only when
/// there is no [EntranceScope].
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
  Curve _curve = Motion.entranceCurve;
  EntranceTracker? _tracker;
  ScrollPosition? _position;
  var _resolved = false;
  var _started = false;
  var _checkScheduled = false;

  /// Without a scope the item samples the speed itself.
  ScrollSpeed? _ownSpeed;
  ScrollSpeed? _speed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_resolved) return;
    _resolved = true;
    final tracker = EntranceScope.maybeOf(context);
    _tracker = tracker;
    if (reduced || (tracker?.hasShown(widget.id) ?? false)) return;
    final controller = AnimationController(
      vsync: this,
      duration: Motion.entranceDuration,
    );
    _controller = controller;
    _opacity = CurvedAnimation(parent: controller, curve: _curve);
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null) {
      _start();
      return;
    }
    _speed = tracker?.speedOf(position) ?? (_ownSpeed = ScrollSpeed(position));
    // Hold at the first frame (invisible) until the item is on screen.
    _position = position..addListener(_onScroll);
    _scheduleCheck();
  }

  void _start() {
    if (_started) return;
    _started = true;
    _position?.removeListener(_onScroll);
    final position = _position;
    _position = null;
    final controller = _controller!;
    final tracker = _tracker;
    tracker?.markShown(widget.id);
    final speed = _speed;
    _speed = null;
    _ownSpeed?.dispose();
    _ownSpeed = null;
    if (position != null &&
        (speed?.current ?? 0) > Motion.entranceSkipVelocity) {
      controller.value = 1;
      return;
    }
    final delay =
        tracker?.nextDelay() ??
        (widget.index < Motion.staggerMaxItems
            ? Motion.staggerStep * widget.index
            : Duration.zero);
    if (delay > Duration.zero) {
      final total = Motion.entranceDuration + delay;
      final begin = delay.inMicroseconds / total.inMicroseconds;
      _curve = Interval(begin, 1, curve: Motion.entranceCurve);
      _opacity!.curve = _curve;
      controller.duration = total;
    }
    controller.forward();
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
    _ownSpeed?.dispose();
    _opacity?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final opacity = _opacity;
    if (controller == null || opacity == null) return widget.child;
    // A rebuild (list grew, viewport resized) may have brought it on screen.
    _scheduleCheck();
    return FadeTransition(
      opacity: opacity,
      child: AnimatedBuilder(
        animation: controller,
        // Its own layer: the rise moves the recorded picture instead of
        // repainting the item (and its whole row) on every frame.
        child: RepaintBoundary(child: widget.child),
        builder: (context, child) => Transform.translate(
          offset: Offset(
            0,
            (1 - _curve.transform(controller.value)) * Motion.entranceOffset,
          ),
          child: child,
        ),
      ),
    );
  }
}
